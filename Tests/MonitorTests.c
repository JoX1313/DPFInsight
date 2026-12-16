#include "../Transport/ELM.h"
#include <assert.h>
#include <stdio.h>
#include <math.h>
int main(void) {
    DPFResult a=dpf_decode(0x0169,"009 0:41691200FF00 1:003300");
    assert(a.valid && a.mask==18 && a.first==100 && a.second==20);
    assert(!dpf_decode(0x0169,"41690000FF00003300").valid);
    assert(dpf_decode(0x018B,"009 0:418B03030000 1:00000000000000").valid);
    assert(!dpf_decode(0x018B,"009 0:418B03030000 1:00000011112211").valid);
    for(int i=0;i<4;i++){
        char reply[32];
        snprintf(reply,sizeof reply,"418B03%02X0000000000",i);
        DPFResult r=dpf_decode(0x018B,reply);
        assert(r.valid && r.first==i && r.mask==3);
    }
    assert(fabs(dpf_decode(0x22202F,"62202F0EC5").first-105)<0.001);
    assert(!dpf_decode(0x22202F,"62202FA8").valid);
    assert(dpf_decode(0x2220A1,"6220A182").first==90);
    assert(dpf_decode(0x22205D,"62205D01F4").first==0.5);
    assert(dpf_decode(0x22205F,"62205F0000").valid);
    assert(!dpf_decode(0x2220C0,"6220C0FFFF").valid);
    assert(dpf_decode(0x2214F5,"6214F5FFFE").first==-2);
    char id[32];
    assert(dpf_identity(0x22F197,"62F197543244",id,32)==3);
    assert(!dpf_identity(0x22F191,"62F197543244",id,32));
    assert(dpf_transition(1,0,0,0,0,0,0)==1);
    assert(dpf_transition(0,0,1,0,0,0,0)==0);
    assert(dpf_transition(-1,0,1,0,0,0,0)==2);
    assert(dpf_transition(-1,1,0,0,0,0,0)==0);
    assert(dpf_transition(0,1,0,1,0,0,0)==3);
    assert(dpf_transition(0,1,0,0,1,0,0)==4);
    assert(dpf_transition(-1,1,0,0,0,0,1)==5);
    assert(dpf_transition(0,1,0,1,1,1,1)==5);
    puts("Monitor test OK");
}
