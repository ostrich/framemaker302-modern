/* Read one UFS1 inode from the checksum-pinned Dell UNIX QCOW2 image. */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum {
    QCOW_CLUSTER_BITS = 16,
    QCOW_CLUSTER_SIZE = 1 << QCOW_CLUSTER_BITS,
    UFS_SECTOR_SIZE = 512,
    UFS_ROOT_SECTOR = 114282,
    UFS_FRAGMENT_SIZE = 1024,
    UFS_BLOCK_SIZE = 4096,
    UFS_INODE_SIZE = 128,
    UFS_DIRECT_BLOCKS = 12,
    UFS_INODE_POINTERS = 40
};

static const uint64_t qcow_offset_mask = UINT64_C(0x00fffffffffffe00);

struct disk {
    FILE *file;
    uint64_t size;
    uint64_t l2_offset;
};

static void fail(const char *message)
{
    fprintf(stderr, "Dell library extraction: %s\n", message);
    exit(EXIT_FAILURE);
}

static uint32_t le32(const unsigned char *bytes)
{
    return bytes[0] | (uint32_t)bytes[1] << 8 |
           (uint32_t)bytes[2] << 16 | (uint32_t)bytes[3] << 24;
}

static uint64_t big_endian(const unsigned char *bytes, size_t length)
{
    uint64_t value = 0;

    for (size_t i = 0; i < length; i++)
        value = (value << 8) | bytes[i];
    return value;
}

static void read_image(FILE *file, uint64_t offset, void *data, size_t size)
{
    if (fseeko(file, (off_t)offset, SEEK_SET) != 0 ||
        fread(data, 1, size, file) != size)
        fail("cannot read QCOW2 image at the requested offset");
}

static uint64_t cluster_offset(FILE *file, uint64_t entry_offset)
{
    unsigned char entry[8];
    read_image(file, entry_offset, entry, sizeof(entry));
    uint64_t descriptor = big_endian(entry, sizeof(entry));
    uint64_t offset = descriptor & qcow_offset_mask;

    /* Bit 63 indicates exclusive allocation. The requested clusters are
       all present, use standard L2 entries and are stored uncompressed. */
    if (offset == 0 || offset % QCOW_CLUSTER_SIZE != 0 ||
        (descriptor & ~(qcow_offset_mask | (UINT64_C(1) << 63))) != 0)
        fail("unsupported QCOW2 cluster descriptor");
    return offset;
}

static struct disk open_disk(const char *path)
{
    FILE *file = fopen(path, "rb");
    if (file == NULL)
        fail(strerror(errno));

    unsigned char header[104];
    read_image(file, 0, header, sizeof(header));
    uint64_t size = big_endian(header + 24, 8);
    uint64_t l1_offset = big_endian(header + 40, 8);

    /* This image fits entirely under a single standard L2 table. */
    if (memcmp(header, "QFI\xfb", 4) != 0 ||
        big_endian(header + 4, 4) != 3 ||
        big_endian(header + 8, 8) != 0 ||       /* Backing file offset */
        big_endian(header + 20, 4) != QCOW_CLUSTER_BITS ||
        big_endian(header + 32, 4) != 0 ||      /* Encryption */
        big_endian(header + 36, 4) != 1 ||      /* L1 entries */
        big_endian(header + 72, 8) != 0 ||      /* Incompatible features */
        size == 0 || size > QCOW_CLUSTER_SIZE / 8 * (uint64_t)QCOW_CLUSTER_SIZE ||
        l1_offset == 0 || (l1_offset & ~qcow_offset_mask) != 0 ||
        l1_offset % QCOW_CLUSTER_SIZE != 0)
        fail("unexpected Dell UNIX QCOW2 layout");

    return (struct disk){file, size, cluster_offset(file, l1_offset)};
}

static void read_ufs(const struct disk *disk, uint64_t offset,
                     unsigned char *data, size_t size)
{
    offset += (uint64_t)UFS_ROOT_SECTOR * UFS_SECTOR_SIZE;
    if (offset > disk->size || size > disk->size - offset)
        fail("UFS read extends past the virtual disk");

    while (size > 0) {
        uint64_t cluster = offset >> QCOW_CLUSTER_BITS;
        size_t within_cluster = offset % QCOW_CLUSTER_SIZE;
        size_t chunk = QCOW_CLUSTER_SIZE - within_cluster;
        if (chunk > size)
            chunk = size;

        uint64_t host_offset = cluster_offset(disk->file, disk->l2_offset + cluster * 8);
        read_image(disk->file, host_offset + within_cluster, data, chunk);
        offset += chunk;
        data += chunk;
        size -= chunk;
    }
}

static void extract_inode(const struct disk *disk, uint32_t number)
{
    unsigned char superblock[1376];
    read_ufs(disk, 8192, superblock, sizeof(superblock));

    uint32_t inode_table = le32(superblock + 16);
    uint32_t group_offset = le32(superblock + 24);
    uint32_t group_mask = le32(superblock + 28);
    uint32_t fragment_count = le32(superblock + 36);
    uint32_t inodes_per_group = le32(superblock + 184);
    uint32_t fragments_per_group = le32(superblock + 188);
    if (le32(superblock + 1372) != 0x00011954 ||
        le32(superblock + 48) != UFS_BLOCK_SIZE ||
        le32(superblock + 52) != UFS_FRAGMENT_SIZE ||
        inodes_per_group == 0 || fragments_per_group == 0)
        fail("unexpected Dell UNIX UFS1 layout");

    uint32_t group = number / inodes_per_group;
    if (group >= le32(superblock + 44))
        fail("inode is outside the UFS cylinder groups");

    uint64_t table_fragment = (uint64_t)group * fragments_per_group + inode_table +
                              (uint64_t)(group & ~group_mask) * group_offset;
    if (table_fragment >= fragment_count)
        fail("inode table is outside the UFS slice");
    uint64_t inode_offset = table_fragment * UFS_FRAGMENT_SIZE +
                            (uint64_t)(number % inodes_per_group) * UFS_INODE_SIZE;

    unsigned char inode[UFS_INODE_SIZE];
    read_ufs(disk, inode_offset, inode, sizeof(inode));
    uint32_t remaining = le32(inode + 8);
    if ((le32(inode) & 0170000) != 0100000 || le32(inode + 12) != 0 ||
        remaining == 0 || remaining > (UFS_DIRECT_BLOCKS + UFS_BLOCK_SIZE / 4) * UFS_BLOCK_SIZE)
        fail("expected a regular UFS1 file using at most one indirect block");

    unsigned char indirect[UFS_BLOCK_SIZE];
    unsigned char block[UFS_BLOCK_SIZE];
    const unsigned char *pointers = inode + UFS_INODE_POINTERS;
    for (size_t i = 0; remaining > 0; i++) {
        if (i == UFS_DIRECT_BLOCKS) {
            uint32_t fragment = le32(pointers);
            if (fragment == 0 || fragment >= fragment_count)
                fail("invalid UFS indirect block");
            read_ufs(disk, (uint64_t)fragment * UFS_FRAGMENT_SIZE, indirect, sizeof(indirect));
            pointers = indirect;
        }

        uint32_t fragment = le32(pointers);
        size_t size = remaining < sizeof(block) ? remaining : sizeof(block);
        if (fragment == 0 || fragment >= fragment_count)
            fail("invalid UFS data block");
        read_ufs(disk, (uint64_t)fragment * UFS_FRAGMENT_SIZE, block, size);
        if (fwrite(block, 1, size, stdout) != size)
            fail("cannot write library");
        pointers += 4;
        remaining -= size;
    }
}

int main(int argc, char **argv)
{
    if (argc != 3) {
        fprintf(stderr, "Usage: %s IMAGE INODE > LIBRARY\n", argv[0]);
        return EXIT_FAILURE;
    }
    char *end;
    errno = 0;
    unsigned long number = strtoul(argv[2], &end, 10);
    if (errno != 0 || argv[2] == end || *end != '\0' || number < 2 || number > UINT32_MAX)
        fail("invalid inode number");

    struct disk disk = open_disk(argv[1]);
    extract_inode(&disk, (uint32_t)number);
    if (fclose(stdout) != 0)
        fail("cannot finish writing library");
    fclose(disk.file);
    return EXIT_SUCCESS;
}
