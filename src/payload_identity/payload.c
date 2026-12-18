/* Profile-driven identity hook for x86 uuplugin (SSO direct string write).
 * Reads /tmp/uu_identity.conf at CheckBound entry; applies type/model/hostname
 * from config and persists for CheckUpgrade/Connect.
 * Strings are written directly into libstdc++ SSO buffers (max 15 bytes).
 */
typedef unsigned long u64;
static long sc1(long n,long a){long r;__asm__ volatile("syscall":"=a"(r):"a"(n),"D"(a):"rcx","r11","memory");return r;}
static long sc3(long n,long a,long b,long c){long r;__asm__ volatile("syscall":"=a"(r):"a"(n),"D"(a),"S"(b),"d"(c):"rcx","r11","memory");return r;}
static long sc4(long n,long a,long b,long c,long d){long r;register long r10 __asm__("r10")=d;__asm__ volatile("syscall":"=a"(r):"a"(n),"D"(a),"S"(b),"d"(c),"r"(r10):"rcx","r11","memory");return r;}
struct Cfg { int enabled; u64 model_cache; char type[16]; char model[16]; char hostname[16]; };
static int exists(const char*path){long fd=sc3(2,(long)path,0,0);if(fd<0)return 0;sc1(3,fd);return 1;}
static int str_eq(const char*s,u64 n,const char*lit){u64 i=0;for(;i<n;++i){if(!lit[i]||s[i]!=lit[i])return 0;}return lit[i]==0;}
static void copy_val(char*dst,u64 dsz,const char*src,u64 n){u64 i=0;if(dsz==0)return;if(n>=dsz)n=dsz-1;for(;i<n;++i)dst[i]=src[i];dst[n]=0;}
static u64 parse_hex(const char*s,u64 n){
    u64 v=0; u64 i=0;
    if(n>2 && s[0]=='0' && (s[1]=='x'||s[1]=='X')) i=2;
    for(; i<n; ++i){
        char ch=s[i]; u64 d;
        if(ch>='0'&&ch<='9') d=(u64)(ch-'0');
        else if(ch>='a'&&ch<='f') d=(u64)(ch-'a'+10);
        else if(ch>='A'&&ch<='F') d=(u64)(ch-'A'+10);
        else continue;
        v=(v<<4)|d;
    }
    return v;
}
static int load_cfg(struct Cfg *c){
    c->enabled=0; c->model_cache=0xb7cf40ULL;
    c->type[0]=c->model[0]=c->hostname[0]=0;
    long fd=sc3(2,(long)"/tmp/uu_identity.conf",0,0);
    if(fd<0)return 0;
    char buf[512];
    long n=sc3(0,fd,(long)buf,(long)sizeof(buf)-1);
    sc1(3,fd);
    if(n<=0)return 0;
    buf[n]=0;
    long i=0;
    while(i<n){
        long le=i; while(le<n && buf[le]!='\n' && buf[le]!='\r')++le;
        long eq=i; while(eq<le && buf[eq]!='=')++eq;
        if(eq<le){
            const char*k=buf+i; u64 kl=(u64)(eq-i);
            const char*v=buf+eq+1; u64 vl=(u64)(le-eq-1);
            if(str_eq(k,kl,"enabled")) c->enabled=(vl==1 && v[0]=='1');
            else if(str_eq(k,kl,"type")) copy_val(c->type,sizeof(c->type),v,vl);
            else if(str_eq(k,kl,"model")) copy_val(c->model,sizeof(c->model),v,vl);
            else if(str_eq(k,kl,"hostname")) copy_val(c->hostname,sizeof(c->hostname),v,vl);
            else if(str_eq(k,kl,"model_cache")) { u64 x=parse_hex(v,vl); if(x) c->model_cache=x; }
        }
        i=le; while(i<n && (buf[i]=='\n'||buf[i]=='\r'))++i;
    }
    return c->enabled && c->type[0] && c->model[0] && c->hostname[0];
}
static void set_sso(void *obj,const char*s){
    char *o=(char*)obj; u64 n=0;
    while(s[n] && n<15) ++n;
    char *p=o+16;
    u64 i=0; for(; i<n; ++i) p[i]=s[i];
    p[n]=0;
    *(char**)o=p;
    *(u64*)(o+8)=n;
}
static void app(char*b,u64*p,u64 cap,const char*s){while(*s&&*p+1<cap)b[(*p)++]=*s++;}
static void log_applied(const char*t,const char*m,const char*h){
    char b[160]; u64 p=0;
    app(b,&p,sizeof(b),"identity type="); app(b,&p,sizeof(b),t);
    app(b,&p,sizeof(b)," model="); app(b,&p,sizeof(b),m);
    app(b,&p,sizeof(b)," host="); app(b,&p,sizeof(b),h);
    b[p++]='\n';
    long fd=sc4(2,(long)"/tmp/uu_identity_verify.log",0x441,0644,0);
    if(fd>=0){sc3(1,fd,(long)b,(long)p);sc1(3,fd);}
}
typedef int (*orig_fn)(void*,void*,unsigned int);
extern char uu_tramp_ptr[] __attribute__((visibility("hidden")));
int __attribute__((section(".text.entry"), used)) uu_hook_entry(void *p1, void *p2, unsigned int mt){
    u64 tramp=*(const u64*)(const void*)uu_tramp_ptr;
    if(p1){
        struct Cfg c;
        if(load_cfg(&c)){
            char *obj=(char*)p1;
            set_sso(obj+0x1820,c.type);
            set_sso(obj+0x188,c.hostname);
            set_sso(obj+0x3b8,c.model);
            set_sso((void*)c.model_cache,c.model);
            if(exists("/tmp/uu_identity_verify.enable")) log_applied(c.type,c.model,c.hostname);
        }
    }
    return ((orig_fn)tramp)(p1,p2,mt);
}
