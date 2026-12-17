#include "../Transport/Signals.h"
#include <assert.h>
#include <stdio.h>
#include <math.h>
#define MATCH(id,s,v) do{DPFResult r=dpf_decode(id,s);assert(r.valid && fabs(r.first-(v))<0.0001);}while(0)
int main(void){
    uint16_t words[31];
    assert(dpf_codes(3,"43 00",words,31)==0);
    assert(dpf_codes(3,"43 02 20 02 24 63",words,31)==2 && words[0]==0x2002 && words[1]==0x2463);
    assert(dpf_codes(7,"008 0:470324632002 1:C100AAAAAAAAAA",words,31)==3 && words[2]==0xc100);
    assert(dpf_codes(10,"4A01C100",words,31)==1);
    assert(dpf_codes(10,"4300",words,31)<0);
    assert(dpf_codes(3,"43010000",words,31)<0);
    assert(dpf_codes(3,"43022463",words,31)<0);
    assert(dpf_codes(3,"43004300",words,31)<0);
    assert(dpf_codes(3,"43012463",words,0)<0);
    assert(dpf_codes(3,"NO DATA",words,31)<0);
    assert(dpf_codes(3,"7F0311",words,31)<0);
    assert(dpf_codes(4,"4400",words,31)<0);
    MATCH(0x0121,"41210100",256); MATCH(0x0131,"4131001A",26);
    MATCH(0x014D,"414DFFFF",65535); MATCH(0x014E,"414E00FF",255); MATCH(0x0130,"41300B",11);
    MATCH(0x0101,"410182070000",1);
    assert(dpf_decode(0x0101,"410182070000").second==2);
    MATCH(0x020200,"4202002463",0x2463);
    MATCH(0x020C00,"420C000D08",834);
    MATCH(0x020500,"42050048",32);
    MATCH(0x020D00,"420D0040",64);
    MATCH(0x020400,"42040033",20);
    assert(!dpf_decode(0x020C00,"420C010D08").valid);
    MATCH(0x0104,"4104FF",100);MATCH(0x010B,"410B64",100);
    MATCH(0x010F,"410F20",-8);MATCH(0x0110,"411003E8",10);
    MATCH(0x011F,"411F012C",300);MATCH(0x0123,"41230DAC",350);
    MATCH(0x012F,"412F33",20);MATCH(0x0133,"413365",101);
    MATCH(0x0146,"414628",0);MATCH(0x0149,"414933",20);MATCH(0x015E,"415E0019",1.25);
    MATCH(0x22179C,"62179C0AAB",0);MATCH(0x221632,"6216320E93",100);
    MATCH(0x22179E,"62179E0E93",100);MATCH(0x221102,"6211028C",100);
    MATCH(0x22081A,"62081A000B",1.1);MATCH(0x22080C,"62080C000A",1);MATCH(0x22081B,"62081B0000",0);
    assert(!dpf_decode(0x22179C,"62179C0000").valid);
    char id[32];
    assert(dpf_identity(0x22F197,"62F197523420322E302054444900FF20",id,32)==10);
    puts("DTC, engine and freeze frame OK");
}
