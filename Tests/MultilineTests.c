#include "../Transport/ELM.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
// Synthetic CAF1 frames with the character counts seen on the MC-IOS report.
int main(void) {
    const char *regen="0090:418B730380011:2C0190AAAAAAAA";
    assert(strlen(regen)==33);
    DPFResult r=dpf_decode(0x018B,regen);
    assert(r.valid && r.first==3 && r.meanMinutes==300 && r.meanKm==400);
    r=dpf_decode(0x018B,"0090:418B600000011:2C0190AAAAAAAA");
    assert(r.valid && r.mask==96 && r.meanMinutes==300 && r.meanKm==400);
    assert(!dpf_decode(0x018B,"0090:418B600000FF1:FFFFFFFFFFFFFF").valid);
    assert(!dpf_decode(0x018B,"0090:418B030300001:00").valid);
    assert(!dpf_decode(0x018B,"0090:418B030300002:000000AAAAAAAA").valid);
    assert(!dpf_decode(0x018B,"0090:418B030300001:000000AAAA").valid);
    assert(!dpf_decode(0x018B,"0090:418B030300001:000000AAAAAAAB").valid);
    assert(!dpf_decode(0x018B,"0090:418B030300001:000000AAAAAAAA2:00000000000000").valid);
    const char *egr="0090:41691200FF001:00330055555555";
    assert(strlen(egr)==33);
    r=dpf_decode(0x0169,egr);
    assert(r.valid && r.first==100 && r.second==20 && r.mask==18);
    assert(!dpf_decode(0x018B,egr).valid);
    char id[32];
    const char *part="00F0:62F18730344C1:393036303231412:4220AAAAAAAAAA";
    assert(strlen(part)==49);
    assert(dpf_identity(0x22F187,part,id,32) && !strcmp(id,"04L906021AB"));
    const char *hw="7F227800F0:62F19130344C1:393036303231412:4220FFFFFFFFFF";
    assert(strlen(hw)==55);
    assert(dpf_identity(0x22F191,hw,id,32) && !strcmp(id,"04L906021AB"));
    assert(!dpf_identity(0x22F197,hw,id,32));
    assert(dpf_identity(0x22F197,"00F0:62F197322E301:6C2054444920202:20205555555555",id,32) && !strcmp(id,"2.0L TDI"));
    puts("Multiline tests OK");
}
