// Same heists but more beautiful 1.1 | Blue Hour, second pass
// SDR. This effect deliberately samples color only.
uniform float Amount < ui_label="Master blend"; ui_type="slider"; ui_min=0.0; ui_max=1.0; > = 0.88;
uniform float Detail < ui_label="Surface detail"; ui_type="slider"; ui_min=0.0; ui_max=1.0; > = 0.32;
uniform float Edge < ui_label="Diagonal smoothing"; ui_type="slider"; ui_min=0.0; ui_max=1.0; > = 0.48;
uniform float Shadow < ui_label="Interior lift"; ui_type="slider"; ui_min=0.0; ui_max=1.0; > = 0.40;
uniform float Grade < ui_label="Steel and tungsten"; ui_type="slider"; ui_min=0.0; ui_max=1.0; > = 0.58;
uniform float Bloom < ui_label="Light scatter"; ui_type="slider"; ui_min=0.0; ui_max=1.0; > = 0.32;
uniform float Glint < ui_label="Specular contrast"; ui_type="slider"; ui_min=0.0; ui_max=1.0; > = 0.40;
texture2D SScene : COLOR;
sampler2D Source11 { Texture=SScene; AddressU=CLAMP; AddressV=CLAMP; MinFilter=LINEAR; MagFilter=LINEAR; };
texture2D SNear { Width=BUFFER_WIDTH/4; Height=BUFFER_HEIGHT/4; Format=RGBA16F; };
texture2D SScratch { Width=BUFFER_WIDTH/4; Height=BUFFER_HEIGHT/4; Format=RGBA16F; };
texture2D SWide { Width=BUFFER_WIDTH/8; Height=BUFFER_HEIGHT/8; Format=RGBA16F; };
sampler2D A11 { Texture=SNear; AddressU=CLAMP; AddressV=CLAMP; MinFilter=LINEAR; MagFilter=LINEAR; };
sampler2D B11 { Texture=SScratch; AddressU=CLAMP; AddressV=CLAMP; MinFilter=LINEAR; MagFilter=LINEAR; };
sampler2D C11 { Texture=SWide; AddressU=CLAMP; AddressV=CLAMP; MinFilter=LINEAR; MagFilter=LINEAR; };
static const float2 px11=float2(BUFFER_RCP_WIDTH,BUFFER_RCP_HEIGHT);
float l11(float3 v) { return dot(v,float3(0.2126,0.7152,0.0722)); }
float3 rgb11(float2 u) { return tex2D(Source11,u).rgb; }
void Vertex11(uint i:SV_VertexID,out float4 pos:SV_Position,out float2 u:TEXCOORD) {
    u=float2((i<<1)&2,i&2);
    pos=float4(u*float2(2,-2)+float2(-1,1),0,1);
}
float4 Gather11(float4 pos:SV_Position,float2 u:TEXCOORD):SV_Target {
    float2 d=px11*float2(1,-1);
    float3 c=(rgb11(u+px11)+rgb11(u-px11)+rgb11(u+d)+rgb11(u-d))*0.25;
    float y=l11(c);
    // Keep colored neon below the white point when accumulating its glow.
    float bright=lerp(y,max(c.r,max(c.g,c.b)),0.34);
    return float4(c*c*smoothstep(0.61,0.97,bright),y);
}
float4 Spread11(sampler2D t,float2 u,float2 r) {
    return tex2D(t,u)*0.227028+
        (tex2D(t,u+1.384615*r)+tex2D(t,u-1.384615*r))*0.316216+
        (tex2D(t,u+3.230769*r)+tex2D(t,u-3.230769*r))*0.070270;
}
float4 Across11(float4 pos:SV_Position,float2 u:TEXCOORD):SV_Target {return Spread11(A11,u,float2(0.00225,0));}
float4 Down11(float4 pos:SV_Position,float2 u:TEXCOORD):SV_Target {return Spread11(B11,u,float2(0,0.00225*BUFFER_WIDTH/BUFFER_HEIGHT));}
float4 Broad11(float4 pos:SV_Position,float2 u:TEXCOORD):SV_Target {
    float2 d=float2(0.0058,0.0058*BUFFER_WIDTH/BUFFER_HEIGHT);
    float2 e=d*float2(1,-1);
    float4 a=tex2D(A11,u)*0.24;
    a+=(tex2D(A11,u+d)+tex2D(A11,u-d)+tex2D(A11,u+e)+tex2D(A11,u-e))*0.09;
    float2 h=float2(1.6*d.x,0),v=float2(0,1.6*d.y);
    return a+(tex2D(A11,u+h)+tex2D(A11,u-h)+tex2D(A11,u+v)+tex2D(A11,u-v))*0.10;
}
float4 Compose11(float4 pos:SV_Position,float2 u:TEXCOORD):SV_Target {
    float4 src=tex2D(Source11,u);
    float y=l11(src.rgb);
    float2 dx=float2(px11.x,0),dy=float2(0,px11.y);
    float n=l11(rgb11(u-dy)),s=l11(rgb11(u+dy)),e=l11(rgb11(u+dx)),w=l11(rgb11(u-dx));
    float low=min(y,min(min(n,s),min(e,w))),high=max(y,max(max(n,s),max(e,w)));
    float spread=high-low;
    float2 t=float2(s-n,w-e);
    t/=max(0.015,length(t));
    float diag=2*abs(t.x*t.y)*smoothstep(0.04,0.22,spread)*(1-smoothstep(0.36,0.70,spread));
    float2 off=t*px11*0.68;
    float3 c=lerp(src.rgb,(rgb11(u+off)+rgb11(u-off))*0.5,diag*Edge);
    float4 a=tex2D(A11,u), b=tex2D(C11,u);
    float sharp=(y-(n+s+e+w)*0.25)*Detail;
    float limiter=min(0.022,0.28*max(0.0,min(high-y,y-low)));
    c+=clamp(sharp,-limiter,limiter)*(1-diag)*(1-smoothstep(0.16,0.40,spread));
    float chroma=max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
    float mask=smoothstep(0.016,0.13,y)*(1-smoothstep(0.84,0.995,y));
    float sat=1-smoothstep(0.12,0.56,chroma);
    float tint=0.5+0.5*sat;
    float3 split=lerp(float3(-0.018,0.004,0.026),float3(0.030,0.009,-0.019),smoothstep(0.23,0.80,y));
    float inside=1-smoothstep(0.12,0.58,b.a);
    float lift=Shadow*0.080*(1-smoothstep(0.11,0.47,y))*(0.62+0.38*inside);
    float micro=0.115*clamp(y-b.a,-0.14,0.14);
    float spec=Glint*smoothstep(0.42,0.84,y)*sat*clamp(y-a.a,0.0,0.23)*0.29;
    float curve=0.40*y*(1-y)*(y-0.44);
    c+=mask*(curve+lift+micro+spec+Grade*tint*split+0.13*sat*(c-l11(c)));
    c+=Bloom*(0.31*a.rgb+0.16*b.rgb)*(1-saturate(c))*smoothstep(0.012,0.13,y);
    float protect=smoothstep(0.42,0.86,spread);
    return float4(lerp(src.rgb,saturate(c),Amount*(1-0.87*protect)),src.a);
}
technique SHMBLight < ui_label="SHMB | Blue Hour 1.1"; ui_tooltip="Color only. Scroll Lock toggles effects."; > {
    pass Gather {VertexShader=Vertex11;PixelShader=Gather11;RenderTarget=SNear;}
    pass Horizontal {VertexShader=Vertex11;PixelShader=Across11;RenderTarget=SScratch;}
    pass Vertical {VertexShader=Vertex11;PixelShader=Down11;RenderTarget=SNear;}
    pass Wide {VertexShader=Vertex11;PixelShader=Broad11;RenderTarget=SWide;}
    pass Composite {VertexShader=Vertex11;PixelShader=Compose11;}
}
