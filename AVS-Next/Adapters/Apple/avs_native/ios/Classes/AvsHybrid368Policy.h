#ifndef AVS_HYBRID_368_POLICY_H
#define AVS_HYBRID_368_POLICY_H
// Portable decision policy for interruption of a fragment-enabled writer.
// Writing and unknown are mutually exclusive native writer states.
typedef enum { AVS368_RELEASE, AVS368_CANCEL, AVS368_FINISH, AVS368_WAIT } Avs368Action;
static inline Avs368Action avs368_stop_action(int writing,int unknown,int finishing){
 if(writing)return finishing?AVS368_WAIT:AVS368_FINISH;
 if(unknown)return AVS368_CANCEL;
 return AVS368_RELEASE; // completed / failed / cancelled
}
#endif
