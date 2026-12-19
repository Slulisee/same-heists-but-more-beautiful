// Optional, for solo use only. Uses just the standard ReShade depth semantic.
// No depth or a flat texture produces no darkening. Never force depth access.
uniform float Strength < ui_label="Contact shading";ui_type="slider";ui_min=0.0;ui_max=0.65; > = 0.30;
uniform bool Reversed < ui_label="Reversed depth"; > = true;
uniform bool PreviewDepth < ui_label="Check depth (near black, far white)"; > = false;
texture2D ContactSrc:COLOR;
texture2D ContactZ:DEPTH;
sampler2D ReadC {Texture=ContactSrc;AddressU=CLAMP;AddressV=CLAMP;};
sampler2D ReadZ {Texture=ContactZ;AddressU=CLAMP;AddressV=CLAMP;MinFilter=POINT;MagFilter=POINT;};
void ContactVertex(uint id:SV_VertexID,out float4 pos:SV_Position,out float2 u:TEXCOORD) {
    u=float2((id<<1)&2,id&2);pos=float4(u*float2(2,-2)+float2(-1,1),0,1);
}
float contactZ(float2 u) {
    float z=tex2Dlod(ReadZ,float4(u,0,0)).r;
    return rcp(max(0.0001,Reversed?z:1-z));
}
float horizon(float2 u,float2 delta,float z) {
    float2 r=(z-float2(contactZ(u+delta),contactZ(u-delta)))/z;
    // Reject depth discontinuities and cancel the slope of a flat plane.
    float2 w=1-smoothstep(0.085,0.22,abs(r));
    return saturate((dot(r,w)-0.005)*15.0)*min(w.x,w.y);
}
float4 ContactPass(float4 pos:SV_Position,float2 u:TEXCOORD):SV_Target {
    float4 c=tex2D(ReadC,u);
    float z=contactZ(u);
    if(PreviewDepth) return float4(saturate(log2(z)/12.0).xxx,1);
    float2 d=float2(BUFFER_RCP_WIDTH,BUFFER_RCP_HEIGHT)*(BUFFER_HEIGHT/1440.0)*clamp(1500.0/z,2.0,12.0);
    float2 a=float2(d.x,0),b=float2(0,d.y),v=d*0.707107,w=v*float2(-1,1);
    float oc=horizon(u,a,z)+horizon(u,b,z)+horizon(u,v,z)+horizon(u,w,z);
    oc+=horizon(u,a*0.48,z)+horizon(u,b*0.48,z)+horizon(u,v*0.48,z)+horizon(u,w*0.48,z);
    float mask=smoothstep(1.05,2.5,z)*(1-smoothstep(2500.0,7500.0,z));
    c.rgb*=1-Strength*mask*oc*0.125*(1-smoothstep(0.60,0.98,max(c.r,max(c.g,c.b))));
    return c;
}
technique SHMBContact < ui_label="SHMB | Experimental contact AO (solo)";ui_tooltip="Optional. Check the depth preview in a solo heist first. Leave off if blank or misaligned."; > {
    pass Occlusion {VertexShader=ContactVertex;PixelShader=ContactPass;}
}
