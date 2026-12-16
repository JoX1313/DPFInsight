#include "../Transport/ELM.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>
#define CHECK(cmd,text,expected) do {DPFResult v=dpf_decode(cmd,text);assert(v.valid && fabs(v.first-(expected))<0.00001);}while(0)
int main(void){
    CHECK(0x22114F,"62 11 4F 06 26",15.74);
    CHECK(0x22114E,"62114EFCF3",-7.81);
    CHECK(0x221156,"62 11 56 00 04 93 E0",300);
    CHECK(0x222609,"62 26 09 04 B0",12);
    CHECK(0x221ABE,"621abeff9c",-1);
    CHECK(0x221ABA,"621ABA0BB8",300);
    CHECK(0x221AC3,"621AC30000",0);
    CHECK(0x22178C,"62178C0130",30.4);
    CHECK(0x2211B2,"6211B21663",300);
    CHECK(0x2210F9,"6210F90AAB",0);
    CHECK(0x221044,"6210440AAB",0);
    CHECK(0x010C,"410c1f40",2000);
    CHECK(0x0100,"410000000001",1);
    CHECK(0x0151,"415104",4);
    CHECK(0x0105,"410582",90);
    CHECK(0x015C,"415C87",95);
    CHECK(0x0142,"41423778",14.2);
    CHECK(0x010D,"410D32",50);
    CHECK(0x017A,"009 0: 41 7A 01 FF 9C 00 1: 00 00 00",-10);
    DPFResult t=dpf_decode(0x017C,"00B 0:417C030D480B 1:5400000000");
    assert(t.valid && t.mask==3 && t.first==300 && t.second==250);
    DPFResult r=dpf_decode(0x018B,"418B1303FF00000000");
    assert(r.valid && r.first==3 && r.mask==19 && r.second==100);
    assert(!dpf_decode(0x018B,"418B0003FF00000000").valid);
    assert(!dpf_decode(0x017A,"417A0000AB00000000").valid);
    assert(!dpf_decode(0x017A,"009 0:417A01FF9C00 2:000000").valid);
    assert(!dpf_decode(0x017A,"008 0:417A01FF9C00 1:000000").valid);
    const char *bad[]={"","7F2231","7F2278","62114E0000","62114F","62114F123","62114F0100AA","62114Fffff","62114F0z00","NO DATA"};
    for(size_t i=0;i<sizeof bad/sizeof *bad;i++)assert(!dpf_decode(0x22114F,bad[i]).valid);
    assert(dpf_data_length(0x018B,"009 0:418B00000000 1:000000")==7);
    assert(dpf_data_length(0x018B,"418B0100")==2);
    assert(dpf_data_length(0x018B,"418C0100")<0);
    assert(dpf_data_length(0x22114F,"7F 22 31")<0);
    assert(dpf_data_length(0x22114F,"62 11 4F 06 26")==2);
    char id[32];
    assert(dpf_identity(0x22F187,"00C 0:62F18730344C 1:393036303231",id,32) && !strcmp(id,"04L906021"));
    assert(!dpf_identity(0x22F187,"62F189313233",id,32));
    ElmFrame f={0};
    const char *raw="22114F\r62 11 4F 06 26\r>";
    for(size_t i=0;raw[i];i++)elm_feed(&f,(const uint8_t*)raw+i,1);
    CHECK(0x22114F,elm_payload(&f,"22114F"),15.74);
    CHECK(0x222609,"7F 22 78 62 26 09 04 A3",11.87);
    CHECK(0x221ABE,"7F2278 7F2278 621ABEFE56",-4.26);
    CHECK(0x221ABA,"621ABA0352",85);
    assert(dpf_identity(0x22F187,"7F2278 00C 0:62F18730344C 1:393036303231",id,32));
    const char *invalid[]={"7F2278","7F0178 62260904A3","7F2231 62260904A3",
                           "7F2278 621ABE04A3","62260904A3 62260904A3","7F2278622609"};
    for(size_t i=0;i<sizeof invalid/sizeof *invalid;i++)assert(!dpf_decode(0x222609,invalid[i]).valid);
    puts("Signal tests OK");
}
