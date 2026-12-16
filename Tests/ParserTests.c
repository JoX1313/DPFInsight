// cc -std=c11 Transport/ELM.c Tests/ParserTests.c -o /tmp/dpf-tests && /tmp/dpf-tests
#include "../Transport/ELM.h"
#include <assert.h>
#include <string.h>
#include <stdio.h>
static int feed(ElmFrame *f, const char *s) {
    return elm_feed(f, (const uint8_t *)s, strlen(s));
}
int main(void) {
    const char *s="ati\r\nELM327  v1.5\r\n>\r";
    for(size_t i=0;i<=strlen(s);++i){
        ElmFrame f={0};
        elm_feed(&f,(const uint8_t*)s,i);
        assert(feed(&f,s+i)==1);
        assert(!strcmp(elm_payload(&f,"ATI"),"ELM327 V1.5"));
    }
    ElmFrame f={0};
    assert(feed(&f,"AT")==0 && !elm_payload(&f,"ATI"));
    assert(feed(&f,"E0\rOK\r>")==1 && !strcmp(elm_payload(&f,"ATE0"),"OK"));
    f=(ElmFrame){0}; assert(feed(&f,"OK>OK>")==-3);
    f=(ElmFrame){0}; assert(feed(&f,"\xFF")==-1);
    f=(ElmFrame){0}; assert(feed(&f,"ATI\r>")==1 && !elm_payload(&f,"ATI"));
    f=(ElmFrame){0}; assert(feed(&f,"\r14.2v\r>")==1 && !strcmp(elm_payload(&f,"ATRV"),"14.2V"));
    const char *bad[]={"?>","CAN ERROR>","no data>","STOPPED>","UNABLE TO CONNECT>","BUFFER FULL>"};
    for(size_t i=0;i<sizeof bad/sizeof *bad;i++){
        f=(ElmFrame){0}; assert(feed(&f,bad[i])==1 && !elm_payload(&f,"ATI") && f.result==-2);
    }
    f=(ElmFrame){0};
    for(int i=0;i<2048;i++) assert(feed(&f,"X")==0);
    assert(feed(&f,"Y")==-1);
    puts("ELM parser OK");
}
