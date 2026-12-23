// Original ED Deep Sky survey texture renderer. Native background unchanged.
// Tile data: public Pan-STARRS DR1 HiPS optical display-color cutouts.
Texture2D<float4> Survey : register(t100);

float3 sampleTile(float2 uv, int2 tile, float texelsPerPixel) {
    // Mips and tile-local bilinear filtering. No sampler state dependency.
    int level = (int)clamp(floor(log2(max(texelsPerPixel,1.0))),0.0,7.0);
    int size = 128 >> level;
    float2 p = uv * (float)size - 0.5;
    int2 baseP = (int2)floor(p);
    float2 f = frac(p);
    int2 o = tile * size;
    int2 lo = clamp(baseP,int2(0,0),int2(size-1,size-1));
    int2 hi = clamp(baseP+int2(1,1),int2(0,0),int2(size-1,size-1));
    float3 c00 = Survey.Load(int3(o+lo,level)).rgb;
    float3 c10 = Survey.Load(int3(o+int2(hi.x,lo.y),level)).rgb;
    float3 c01 = Survey.Load(int3(o+int2(lo.x,hi.y),level)).rgb;
    float3 c11 = Survey.Load(int3(o+hi,level)).rgb;
    return lerp(lerp(c00,c10,f.x),lerp(c01,c11,f.x),f.y);
}
float3 galaxy(float3 d, float footprint, float3 centre, float3 east, float3 north,
              float halfTan, float cosEdge, int2 tile, float gain) {
    float z = dot(d,centre);
    [branch] if(z < cosEdge) return 0.0;
    // Explicit WCS: ICRS TAN, east left, north up.
    float2 uv = 0.5 - float2(dot(d,east),dot(d,north))/(2.0*z*halfTan);
    [branch] if(any(uv<0.0)||any(uv>1.0)) return 0.0;
    float texelsPerPixel = footprint * (64.0/halfTan);
    return gain * sampleTile(uv,tile,texelsPerPixel);
}
float4 main(float4 ray:TEXCOORD1):SV_Target0 {
    float n2=dot(ray.xyz,ray.xyz);
    if(n2<1e-8) discard;
    float3 d=ray.xyz*rsqrt(n2);
    // Evaluate derivatives before any divergent per-galaxy branch.
    float footprint=max(length(ddx(d)),length(ddy(d)));
    float3 light=0.0;
    // M81
    light += galaxy(d,footprint,float3(-0.4643944039,0.6547415157,-0.5963651442),float3(-0.1255347456,0.6179164724,0.7761573686),float3(-0.8766862981,-0.4353076852,0.2047641423),0.0107751635,0.9998838161,int2(0,0),0.570);
    // M82
    light += galaxy(d,footprint,float3(-0.4738298858,0.6503362567,-0.5937575200),float3(-0.1264489440,0.6170188696,0.7767228457),float3(-0.8714906218,-0.4431145087,0.2101276476),0.0056444547,0.9999680417,int2(1,0),0.570);
    // M51
    light += galaxy(d,footprint,float3(-0.3533045559,0.9308053230,-0.0936874663),float3(-0.5999043845,-0.1485768076,0.7861549858),float3(-0.7178374609,-0.3339556600,-0.6108870574),0.0124308482,0.9998454098,int2(2,0),0.570);
    // M101
    light += galaxy(d,footprint,float3(-0.4923818344,0.8640237032,-0.1049912830),float3(-0.6351043569,-0.2741784973,0.7221278332),float3(-0.5951492125,-0.4222430485,-0.6837457297),0.0147033640,0.9997837812,int2(3,0),0.570);
    // M104
    light += galaxy(d,footprint,float3(0.5514819877,0.7787830220,0.2989391608),float3(-0.5238559564,0.0444352279,0.8506470757),float3(-0.6491860706,0.6257176001,-0.4324753526),0.0071480086,0.9999488099,int2(4,0),0.570);
    // M64
    light += galaxy(d,footprint,float3(0.0678966495,0.9952664380,0.0695324552),float3(-0.5523309067,-0.0205422085,0.8333718181),float3(-0.8308553512,0.0949880783,-0.5483216669),0.0092340556,0.9999146431,int2(5,0),0.570);
    // M63
    light += galaxy(d,footprint,float3(-0.2603213641,0.9626330713,-0.0746348276),float3(-0.5812093484,-0.0945093370,0.8082472880),float3(-0.7709918812,-0.2537824960,-0.5840941396),0.0088565558,0.9999214706,int2(6,0),0.570);
    // M106
    light += galaxy(d,footprint,float3(-0.2400120895,0.9325911126,-0.2695700532),float3(-0.4841393220,0.1256986977,0.8659150965),float3(-0.8414293279,-0.3383395544,-0.4213348218),0.0119478708,0.9998571789,int2(7,0),0.570);
    clip(max(light.r,max(light.g,light.b))-0.000001);
    return float4(light,0.0);
}
