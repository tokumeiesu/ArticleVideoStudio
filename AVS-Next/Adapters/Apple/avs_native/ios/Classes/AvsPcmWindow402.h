#ifndef AVS_PCM_WINDOW402_H
#define AVS_PCM_WINDOW402_H
#include <stdint.h>
#include <limits.h>
/* Intersect a decoded timestamped block with the requested output window.
 * Advance across a gap without dropping the still-pending block. No platform API. */
typedef struct { int64_t begin, end; int exhausted; } AvsPcmSpan402;
static inline int avs_pcm_span402(int64_t pos,int64_t limit,int64_t at,int64_t count,AvsPcmSpan402* span){
 if(!span||pos<0||limit<pos||at<0||count<=0||at>INT64_MAX-count)return 0;
 int64_t finish=at+count;
 if(finish<=pos){*span=(AvsPcmSpan402){pos,pos,1};return 1;}
 int64_t begin=at>pos?at:pos;if(begin>limit)begin=limit;
 int64_t end=finish<limit?finish:limit;if(end<begin)end=begin;
 *span=(AvsPcmSpan402){begin,end,end>=finish};return 1;
}
#endif
