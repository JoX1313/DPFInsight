#include "Signals.h"
#include <ctype.h>
#include <string.h>

static int nibble(char c) {
    if(c>='0' && c<='9') return c-'0';
    if(c>='A' && c<='F') return c-'A'+10;
    return -1;
}
// ELM autoformat removes ISO-TP PCI. For long frames it emits LEN 0: ... 1: ...
static int payload(uint32_t req,const char *s,uint8_t *b) {
    if (!s) return -1;
    char flat[180];
    int n=0;
    for (;*s;s++) {
        if (isspace((unsigned char)*s)) continue;
        if (n>=179) return -1;
        flat[n++]=(char)toupper((unsigned char)*s);
    }
    flat[n]=0;
    int pos=0, len=0, count=0, seq=0;
    // Allow only complete service-matched pending responses before the final
    // reply. The positive response must still match the exact requested DID.
    if ((req>>16)==0x22) {
        while (n>=6 && !memcmp(flat,"7F2278",6)) {
            n-=6;
            memmove(flat,flat+6,(size_t)n+1);
        }
    }
    if (strchr(flat,':')) {
        if(n<7 || flat[4]!=':') return -1;
        for(int i=0;i<3;i++){
            int v=nibble(flat[i]); if(v<0) return -1;
            len=16*len+v;
        }
        if(len<8 || len>64) return -1;
        pos=3;
    }
    while(pos<n){
        if(len && (count==0 || (count>=6 && (count-6)%7==0))){
            if(pos+2>n || nibble(flat[pos])!=seq++ || flat[pos+1]!=':') return -1;
            pos+=2;
        }
        if(pos+2>n || count>=64) return -1;
        int a=nibble(flat[pos]),d=nibble(flat[pos+1]);
        if(a<0 || d<0) return -1;
        b[count++]=(uint8_t)(a*16+d);
        pos+=2;
    }
    // Some CAF1 firmwares keep padding in the final numbered line.
    if(len && count!=len) {
        int padded=6+7*((len-6+6)/7);
        if(count!=padded || count<len)return -1;
        // Only a complete final CAN row may extend beyond the declared length.
        // CAF1 clones can expose the vehicle's nonzero filler.
        for(int i=len+1;i<count;i++)if(b[i]!=b[len])return -1;
        count=len;
    }
    if(req==0x1902AF) {
        if(count<3 || b[0]!=0x59 || b[1]!=2 || !(b[2]&0xAF) || (count-3)%4)return -1;
        for(int i=3;i<count;i+=4) if(!(b[i+3]&b[2]) || !(b[i]|b[i+1]|b[i+2]))return -1;
        return count;
    }
    if(req==3 || req==7 || req==10) {
        if(count<2 || b[0]!=req+64 || count!=2+2*b[1])return -1;
        return count;
    }
    if ((req>>16)==2) {
        if(count<=3 || b[0]!=0x42 || b[1]!=((req>>8)&255) || b[2]!=0 || (req&255))return -1;
        memmove(b,b+3,(size_t)(count-3));
        return count-3;
    }
    int uds=(req>>16)==0x22;
    int head=uds?3:2;
    if(!uds && (req>>8)!=1) return -1;
    if(count<=head || b[0]!=(uds?0x62:0x41) || b[head-1]!=(req&255)) return -1;
    if(uds && b[1]!=((req>>8)&255)) return -1;
    memmove(b,b+head,(size_t)(count-head));
    return count-head;
}

int dpf_data_length(uint32_t req, const char *s) {
    uint8_t bytes[64];
    return payload(req, s, bytes);
}

int dpf_identity(uint32_t req,const char *s,char *out,int capacity){
    if(!out || (req!=0x22F187 && req!=0x22F189 && req!=0x22F191 && req!=0x22F197))return 0;
    uint8_t bytes[64];
    int n=payload(req,s,bytes);
    if(n<=0 || n>=capacity || n>20) return 0;
    while(n && (bytes[n-1]==0xff || bytes[n-1]==0 || bytes[n-1]==' ')) n--;
    int j=0;
    for(int i=0;i<n;i++){
        if(bytes[i]==' ' && req!=0x22F197) continue;
        if(req==0x22F197 && (bytes[i]==' ' || bytes[i]=='/')) {out[j++]=(char)bytes[i];continue;}
        if(!isalnum(bytes[i]) && bytes[i]!='-' && bytes[i]!='.')return 0;
        out[j++]=(char)toupper(bytes[i]);
    }
    out[j]=0;
    return j;
}
static unsigned u16(const uint8_t *b){return 256u*b[0]+b[1];}
int dpf_codes(uint32_t req, const char *s, uint16_t *codes, int capacity) {
    if(!codes || (req!=3 && req!=7 && req!=10))return -1;
    uint8_t bytes[64];
    if(payload(req,s,bytes)<2 || bytes[1]>capacity)return -1;
    for(int i=0;i<bytes[1];i++) {
        unsigned code=u16(bytes+2+i*2);
        if(!code)return -1;
        codes[i]=(uint16_t)code;
    }
    return bytes[1];
}
static int s16(const uint8_t *b){int x=(int)u16(b);return x>=32768?x-65536:x;}
DPFResult dpf_decode(uint32_t req,const char *s){
    uint8_t b[64]={0};
    DPFResult r={0};
    int n=payload(req,s,b);
    if(n<1) return r;
    r.mask=1;
    switch(req){
        case 0x0121: case 0x0131: case 0x014D: case 0x014E:
            if(n!=2)return r;
            r.first=u16(b);break;
        case 0x0130: if(n!=1)return r;r.first=b[0];break;
        case 0x0101: if(n!=4)return r;r.first=b[0]>>7;r.second=b[0]&127;break;
        case 0x020200: if(n!=2)return r;r.first=u16(b);break;
        case 0x020C00: if(n!=2)return r;r.first=u16(b)/4.0;break;
        case 0x020500: case 0x010F: case 0x0146: case 0x221102:
            if(n!=1)return r;
            r.first=b[0]-40;break;
        case 0x020D00: case 0x010B: case 0x0133: if(n!=1)return r;r.first=b[0];break;
        case 0x020400: case 0x0104: case 0x012F: case 0x0149:
            if(n!=1)return r;
            r.first=b[0]*100.0/255;break;
        case 0x0110: if(n!=2)return r;r.first=u16(b)/100.0;break;
        case 0x011F: if(n!=2)return r;r.first=u16(b);break;
        case 0x0123: if(n!=2)return r;r.first=u16(b)/10.0;break;
        case 0x015E: if(n!=2)return r;r.first=u16(b)/20.0;break;
        case 0x22081A: case 0x22080C: case 0x22081B:
            if(n!=2 || u16(b)==65535)return r;
            r.first=u16(b)/10.0;break;


        case 0x0100: if(n!=4) return r; r.first=1;break;
        case 0x0151: case 0x010D: if(n!=1)return r;r.first=b[0];break;
        case 0x0105: case 0x015C: if(n!=1)return r;r.first=b[0]-40;break;
        case 0x010C: if(n!=2)return r;r.first=u16(b)/4.0;break;
        case 0x0142: if(n!=2)return r;r.first=u16(b)/1000.0;break;
        case 0x017A:
            if(n!=7 || !(b[0]&1))return r;
            r.first=s16(b+1)/10.0;break; // kPa / 0.1 -> hPa
        case 0x017C:
            if(n!=9 || !(b[0]&3))return r;
            r.mask=b[0]&3;
            r.first=u16(b+1)/10.0-40;
            r.second=u16(b+3)/10.0-40;break;
        case 0x018B:
            if(n!=7 || !(b[0]&0x71) || (b[0]&0x80))return r;
            r.mask=b[0]&0x73;
            if((r.mask&32) && u16(b+3)!=65535) r.meanMinutes=(int)u16(b+3);
            else r.mask &= ~32;
            if((r.mask&64) && u16(b+5)!=65535) r.meanKm=(int)u16(b+5);
            else r.mask &= ~64;
            if(!(r.mask&0x71))return r;
            r.first=b[1]&3;
            r.second=b[2]*100.0/255;break;
        case 0x22114E: case 0x221ABE: case 0x222609:
            if(n!=2 || u16(b)==0x7fff || u16(b)==0x8000)return r;
            r.first=s16(b)/100.0;break;
        case 0x22114F:
            if(n!=2 || u16(b)==0xffff)return r;
            r.first=u16(b)/100.0;break;
        case 0x221156:
            if(n!=4 || (u16(b)==65535 && u16(b+2)==65535))return r;
            r.first=(65536.0*u16(b)+u16(b+2))/1000.0;break;
        case 0x221ABA: case 0x22178C:
            if(n!=2 || u16(b)==65535)return r;
            r.first=u16(b)/10.0;break;
        case 0x221ABD: case 0x22115E: {
            if(n!=4)return r;
            uint32_t raw=((uint32_t)u16(b)<<16)|u16(b+2);
            if(raw==UINT32_MAX)return r;
            r.first=req==0x221ABD ? raw*0.00000011921 : raw/60.0;
            break;
        }
        case 0x221ABF: case 0x221AC1:
            if(n!=2 || u16(b)==65535)return r;
            r.first=u16(b)/(req==0x221ABF ? 128.0 : 100.0);
            if(req==0x221ABF && r.first==0)return r;
            break;
        case 0x221AC9:
            if(n!=1 || b[0]==255)return r;
            r.first=b[0];break;
        case 0x0169:
            if(n!=7 || !(b[0]&18) || (b[0]&0xC0))return r;
            r.mask=b[0]&18;
            r.first=b[2]*100.0/255;
            r.second=b[5]*100.0/255;break;
        case 0x22205D: case 0x22205F: case 0x2220C0:
            if(n!=2 || u16(b)==65535)return r;
            r.first=u16(b)/1000.0;break;
        case 0x2214F5:
            if(n!=2 || u16(b)==0x8000 || u16(b)==0x7fff)return r;
            r.first=s16(b);break;
        case 0x2220A1:
            if(n!=1 || b[0]==255)return r;
            r.first=b[0]-40;break;
        case 0x221632: case 0x22179E: case 0x22202F: case 0x22179C:
            if(n!=2 || u16(b)<2231 || u16(b)>4931)return r;
            r.first=u16(b)/10.0-273.1;break;
        case 0x221AC3:
            if(n!=2 || u16(b)==65535)return r;
            r.first=u16(b)*127.998/65535*60;break;
        case 0x2211B2: case 0x2210F9: case 0x221044:
            if(n!=2 || u16(b)==65535)return r;
            r.first=u16(b)/10.0-273.1;break;
        default: return r;
    }
    r.valid=1;
    return r;
}

// A missing sample or transport loss is never interpreted as an interruption.
// Heuristics only flag a possibility and do not assign an active/passive type.
int dpf_transition(int ecu, int tracking, int hotDecline, int reset,
                   int interruptionsIncreased, int cool, int gap) {
    if(gap) return tracking ? 5 : 0;
    if(ecu==1)return 1;
    if(!tracking)return ecu<0 && hotDecline ? 2 : 0;
    if(reset)return 3;
    if(interruptionsIncreased)return 4;
    if(ecu==0 || cool)return 5;
    return 0;
}

int dpf_uds(const char *s, uint8_t *out, int capacity) {
    uint8_t bytes[64];
    int n = payload(0x1902AF,s,bytes);
    if (!out || n<3 || capacity<n) return -1;
    memcpy(out,bytes,(size_t)n);
    return n;
}
