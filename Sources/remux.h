#include <stddef.h>
#include <stdint.h>

// Turns the fragmented MP4 files of YouTube into segments of HLS, the only kind of stream iOS 5 can join
// from separate picture and sound: H.264 into MPEG-TS, AAC into ADTS. Nothing is transcoded.

typedef struct Track Track;
// data: the beginning of the file up to the end of its index (sidx). NULL if it is not H.264 or AAC.
Track *TrackOpen(const uint8_t *data, size_t length);
void TrackClose(Track *);
int TrackIsVideo(const Track *);
int TrackCount(const Track *);          // parts in the index
void TrackPart(const Track *, int part, uint64_t *offset, uint32_t *size, double *duration);

// Converts one part while it is being downloaded. `write` returns 0 to stop. The track must outlive it.
// later: seconds added to its times; place: its number in the playlist, where a part can come several times.
typedef struct Remux Remux;
Remux *RemuxOpen(const Track *, int part, double later, int place, int (*write)(void *context, const void *bytes, size_t length), void *context);
int RemuxFeed(Remux *, const uint8_t *bytes, size_t length);     // 0 when broken or stopped
int RemuxFinish(Remux *);                                       // 0 when something is missing
void RemuxClose(Remux *);
