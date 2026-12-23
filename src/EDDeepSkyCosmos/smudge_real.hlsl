// Packed catalogue metadata and conservative angular cell index.
Texture2D<float4> PointData : register(t100);
static const int GROUPS=9;
static const int META_START=221184;
static const uint GAL_COUNT=1000;
uint4 readBytes(int i) {
    return (uint4)round(PointData.Load(int3(i%1024,i/1024,0))*255.0);
}
float signed24(uint4 a) {
    return ((float)(a.x+(a.y<<8)+(a.z<<16))/16777215.0)*2.0-1.0;
}
int cellFor(float3 d) {
    float3 a=abs(d);
    int f;float2 uv;
    if(a.x>=a.y && a.x>=a.z){f=d.x>=0.0?0:1;uv=d.yz/a.x;}
    else if(a.y>=a.z){f=d.y>=0.0?2:3;uv=d.xz/a.y;}
    else {f=d.z>=0.0?4:5;uv=d.xy/a.z;}
    int2 cell=clamp((int2)floor((uv*0.5+0.5)*64.0),int2(0,0),int2(63,63));
    return (f*4096 + cell.y*64 + cell.x)*GROUPS;
}
float3 directionAt(int j) {
    return normalize(float3(signed24(readBytes(j)),signed24(readBytes(j+1)),signed24(readBytes(j+2))));
}

float3 renderSmudge(float3 d,float footprint,uint id) {
    int j=META_START+((int)id-1)*4;
    float3 delta=d-directionAt(j);
    float ds=dot(delta,delta);
    // Exact 0.8-degree catalogue lookup bound. Use vector distance, not
    // 1-dot(d,c) to retain precision for extremely tiny angular objects.
    [branch] if(ds>0.00019494) return 0.0;
    uint4 p=readBytes(j+3);
    float sigma=((float)(p.x+(p.y<<8))/65535.0)*0.002*1.0;
    float flux=(float)(p.z+(p.w<<8))/65535.0;
    // Conserve approximate integrated visibility when subpixel. This is
    // a neutral Gaussian approximation, not survey photometry.
    float pix=clamp(0.44*footprint,0.000001,0.0040);
    float var=min(sigma*sigma+pix*pix,0.0000210);
    [branch] if(ds>9.0*var) return 0.0;
    float peak=min(0.11,0.100*flux*0.00000009/max(var,1e-12));
    return float3(.95,.90,.86)*peak*exp(-0.5*ds/max(var,1e-12));
}

float4 main(float4 ray:TEXCOORD1):SV_Target0 {
    float n2=dot(ray.xyz,ray.xyz);
    if(n2<1e-8) discard;
    float3 d=ray.xyz*rsqrt(n2);
    float footprint=max(length(ddx(d)),length(ddy(d)));
    int cell=cellFor(d);
    float3 light=0.0;
    [loop] for(int group=0;group<GROUPS;group++) {
        uint4 bytes=readBytes(cell+group);
        uint id0=bytes.x+(bytes.y<<8);
        uint id1=bytes.z+(bytes.w<<8);
        [branch] if(id0>0 && id0<=GAL_COUNT) light+=renderSmudge(d,footprint,id0);
        [branch] if(id1>0 && id1<=GAL_COUNT) light+=renderSmudge(d,footprint,id1);
        [branch] if(id1==0) break;
    }
    clip(max(light.r,max(light.g,light.b))-0.000001);
    return float4(light,0.0);
}
