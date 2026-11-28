// Minimal declarations for the system libarchive (/usr/lib/libarchive.2.dylib).
// The macOS SDK ships libarchive.tbd but not archive.h, so only the
// functions Mihiraki uses are declared here. Signatures follow
// libarchive 3.x (https://github.com/libarchive/libarchive/blob/master/libarchive/archive.h).
#ifndef MIHIRAKI_ARCHIVE_SHIM_H
#define MIHIRAKI_ARCHIVE_SHIM_H

#include <stddef.h>
#include <stdint.h>
#include <sys/types.h>

#define ARCHIVE_EOF 1
#define ARCHIVE_OK 0
#define ARCHIVE_RETRY (-10)
#define ARCHIVE_WARN (-20)
#define ARCHIVE_FAILED (-25)
#define ARCHIVE_FATAL (-30)

#define AE_IFMT 0170000
#define AE_IFREG 0100000

struct archive;
struct archive_entry;

struct archive *archive_read_new(void);
int archive_read_support_filter_all(struct archive *);
int archive_read_support_format_all(struct archive *);
int archive_read_open_filename(struct archive *, const char *filename, size_t block_size);
int archive_read_next_header(struct archive *, struct archive_entry **);
ssize_t archive_read_data(struct archive *, void *buffer, size_t length);
int archive_read_data_skip(struct archive *);
int archive_read_free(struct archive *);
const char *archive_error_string(struct archive *);

const char *archive_entry_pathname(struct archive_entry *);
const char *archive_entry_pathname_utf8(struct archive_entry *);
mode_t archive_entry_filetype(struct archive_entry *);

#endif
