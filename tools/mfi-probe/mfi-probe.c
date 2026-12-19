// Probe the Apple MFi coprocessor the way ZLink's libzjL10001.so does (read 2026-12-03, MFi_IC_check at 0xc0bc8):
// I2C_RETRIES 5, I2C_SLAVE_FORCE 0x11 then 0x10, a plain write() of the register address retried every 5 ms
// (the chip NACKs while it wakes up), waits 50 ms, then a plain read() retried every 5 ms. (xcertplay reads right after the select, without that wait.)
// Usage (root on the unit): mfi-probe [/dev/i2c-5]
#include <errno.h>
#include <fcntl.h>
#include <linux/i2c-dev.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

static int retry_write(int fd, const unsigned char *buf, int len) {
    for (int i = 0; i < 30; i++) {
        if (write(fd, buf, len) == len) return i;
        usleep(5000);
    }
    return -1;
}

static int retry_read(int fd, unsigned char *buf, int len) {
    for (int i = 0; i < 40; i++) {
        if (read(fd, buf, len) == len) return i;
        usleep(5000);
    }
    return -1;
}

// Write the register address, wait like ZLink, read len bytes. Returns 0 on success.
static int reg_read(int fd, unsigned char reg, unsigned char *out, int len) {
    int w = retry_write(fd, &reg, 1);
    if (w < 0) { printf("    reg 0x%02x: write NACK after 30 tries (errno %d %s)\n", reg, errno, strerror(errno)); return -1; }
    usleep(50000);
    int r = retry_read(fd, out, len);
    if (r < 0) { printf("    reg 0x%02x: read NACK after 40 tries (errno %d %s)\n", reg, errno, strerror(errno)); return -1; }
    printf("    reg 0x%02x: ok (write tries %d, read tries %d):", reg, w + 1, r + 1);
    for (int i = 0; i < len; i++) printf(" %02x", out[i]);
    printf("\n");
    return 0;
}

int main(int argc, char **argv) {
    const char *path = argc > 1 ? argv[1] : "/dev/i2c-5";
    int fd = open(path, O_RDWR);
    if (fd < 0) { printf("open %s: %s\n", path, strerror(errno)); return 2; }
    if (ioctl(fd, I2C_RETRIES, 5) < 0) printf("I2C_RETRIES: %s (going on)\n", strerror(errno));
    int found = 0;
    const int addrs[] = {0x11, 0x10};
    for (int a = 0; a < 2; a++) {
        printf("%s addr 0x%02x\n", path, addrs[a]);
        if (ioctl(fd, I2C_SLAVE_FORCE, addrs[a]) < 0) { printf("  I2C_SLAVE_FORCE: %s\n", strerror(errno)); continue; }
        unsigned char b[8] = {0};
        // 0x00 device version, 0x01 firmware, 0x02/0x03 protocol major/minor, 0x04 device ID (4), 0x30 cert length (2)
        if (reg_read(fd, 0x00, b, 1) == 0) {
            found = 1;
            unsigned char version = b[0];
            reg_read(fd, 0x02, b, 2);
            reg_read(fd, 0x04, b, 4);
            reg_read(fd, 0x30, b, 2);
            printf("  MFi chip FOUND at 0x%02x (device version 0x%02x)\n", addrs[a], version);
            break;
        }
    }
    close(fd);
    if (!found) printf("no MFi chip answered on %s\n", path);
    return found ? 0 : 1;
}
