// Main's disk code (support/dec/dec_disk.cpp) for the bench of the whole way.
// The bench gives the HPS bus, the DDR3 area, a clock and the images, which
// can fail; see tb_full.cpp. Each has an empty file, for its name and what Main
// puts next to it.
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <string>
#include <sys/stat.h>
#include <unistd.h>
#include "file_io.h"

extern "C" {
	uint16_t dkm_word(uint16_t v);
	void     dkm_enable(int on);
	void    *dkm_area();
	unsigned long dkm_ms();
	void     dkm_info(const char *text);
	// the images: an errno, or the bytes done in *done
	int      dkm_read(int slot, void *p, size_t n, uint64_t at, size_t *done);
	int      dkm_write(int slot, const void *p, size_t n, uint64_t at, size_t *done);
	int      dkm_sync(int slot);
}

static int opening, slot_of[1024];
static int img_open(const char *path, int flags) {
	int fd = open(path, flags);
	if (!(flags & O_DIRECTORY) && fd >= 0 && fd < 1024) slot_of[fd] = opening;
	return fd;
}
static ssize_t img_read(int fd, void *p, size_t n, off64_t at) {
	size_t d = 0;
	int e = dkm_read(slot_of[fd], p, n, at, &d);
	if (e) errno = e;
	return e ? -1 : (ssize_t)d;
}
static ssize_t img_write(int fd, const void *p, size_t n, off64_t at) {
	size_t d = 0;
	int e = dkm_write(slot_of[fd], p, n, at, &d);
	if (e) errno = e;
	return e ? -1 : (ssize_t)d;
}
static int img_sync(int fd) { int e = dkm_sync(slot_of[fd]); if (e) errno = e; return e ? -1 : 0; }

#define open img_open
#define pread64 img_read
#define pwrite64 img_write
#define fdatasync img_sync
#include "support/dec/dec_disk.cpp"
#undef open
#undef pread64
#undef pwrite64
#undef fdatasync

fileTYPE::fileTYPE() { memset((void *)this, 0, sizeof(*this)); }
fileTYPE::~fileTYPE() {}
unsigned long GetTimer(unsigned long offset) { return dkm_ms() + offset; }
void EnableIO() { dkm_enable(1); }
void DisableIO() { dkm_enable(0); }
uint16_t fpga_spi(uint16_t w) { return dkm_word(w); }
uint16_t spi_uio_cmd_cont(uint16_t cmd) { EnableIO(); return dkm_word(cmd); }
void spi_block_read(uint8_t *a, int, int n) { for (int i = 0; i < n; i += 2) { uint16_t v = dkm_word(0); a[i] = v; a[i + 1] = v >> 8; } }
void spi_block_write(const uint8_t *a, int, int n) { for (int i = 0; i < n; i += 2) dkm_word(a[i] | a[i + 1] << 8); }
uint32_t dec_disk_ddr() { return dkm_area() ? 0x30A00000 : 0; }
void *shmem_map(uint32_t, uint32_t) { return dkm_area(); }
int user_io_get_width() { return 1; }
void user_io_bufferinvalidate(unsigned char) {}
void diskled_on() {}
int dec_is_disk(int index) { return index < 4; }
void Info(const char *text, int, int, int, int) { dkm_info(text); }

static fileTYPE file[4];
static std::string folder;
static std::string img_name(int slot) { return folder + "/disk" + std::to_string(slot) + ".img"; }
extern "C" {
	int dkm_errors() {	// it has error replies
#ifdef RQ_CAPS
		return 1;
#else
		return 0;
#endif
	}
	void dkm_close(int slot) { dec_disk_close(slot); if (file[slot].filp) fclose(file[slot].filp); file[slot].filp = 0; }
	void dkm_mount(int slot, uint64_t size, int ro) {
		if (folder.empty()) {
			const char *t = getenv("TMPDIR");
			folder = std::string(t ? t : "/tmp") + "/dkXXXXXX";
			if (!mkdtemp(&folder[0])) abort();
		}
		if (size) file[slot].filp = fopen(img_name(slot).c_str(), "a+");
		file[slot].size = size;
		file[slot].mode = ro ? O_RDONLY : O_RDWR | O_SYNC;
		sprintf(file[slot].name, "disk %d", slot);
	}
	int dkm_marks() {	// it knows READ LONG and WRITE LONG
#ifdef RQ_LONG
		return 1;
#else
		return 0;
#endif
	}
	// its file next to the image, in bytes
	long dkm_meta(int slot) {
		struct stat st;
		return stat((img_name(slot) + ".meta").c_str(), &st) ? -1 : (long)st.st_size;
	}
	void dkm_end() {
		for (int i = 0; i < 4; i++) for (const char *x : {"", ".meta"}) unlink((img_name(i) + x).c_str());
		rmdir(folder.c_str());
	}
	void dkm_mounted(int slot) { dec_disk_mounted(slot); }
	int dkm_service(int slot, int op, uint64_t lba, int sz) { opening = slot; return dec_disk_service(slot, &file[slot], op, lba, sz, slot << 8); }
	void dkm_poll() { dec_disk_poll(); }
	int dkm_held(int slot) {	// what it has is not all on the card
#ifdef RQ_CAPS
		return slots[slot] && slots[slot]->fd >= 0 && slots[slot]->held;
#else
		return 0;
#endif
	}
	// everything written, but for the slots with an error
	void dkm_settle() {
		pthread_mutex_lock(&lock);
		for (int i = 0; i < 4; i++) if (slots[i] && slots[i]->fd >= 0) {
			queue_open(slots[i]);
			while (slots[i]->pending && !dkm_held(i)) pthread_cond_wait(&done, &lock);
		}
		pthread_mutex_unlock(&lock);
	}
}
