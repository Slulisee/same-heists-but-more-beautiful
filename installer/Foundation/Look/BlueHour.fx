// CrewPlus | Blue Hour 1.0 | PAYDAY 2, Direct3D 11, SDR
// Uses only the back buffer. No depth access, external LUT or add-on needed.
uniform float Amount < ui_label = "Master blend"; ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.92;
uniform float Detail < ui_label = "Surface detail"; ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.52;
uniform float Contrast < ui_label = "Local contrast"; ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.40;
uniform float Shadow < ui_label = "Shadow detail"; ui_type = "slider"; ui_min = -0.5; ui_max = 1.0; > = 0.36;
uniform float Grade < ui_label = "Cool steel and warm lamps"; ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.65;
uniform float Light < ui_label = "Light diffusion"; ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.41;
uniform float ColorBoost < ui_label = "Muted color recovery"; ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.42;
uniform float Edge < ui_label = "Edge smoothing"; ui_type = "slider"; ui_min = 0.0; ui_max = 1.0; > = 0.48;

texture2D Scene : COLOR;
sampler2D InputColor { Texture = Scene; AddressU = CLAMP; AddressV = CLAMP; MinFilter = LINEAR; MagFilter = LINEAR; };
texture2D LocalA { Width = BUFFER_WIDTH / 4; Height = BUFFER_HEIGHT / 4; Format = RGBA16F; };
texture2D LocalB { Width = BUFFER_WIDTH / 4; Height = BUFFER_HEIGHT / 4; Format = RGBA16F; };
sampler2D BufA { Texture = LocalA; AddressU = CLAMP; AddressV = CLAMP; MinFilter = LINEAR; MagFilter = LINEAR; };
sampler2D BufB { Texture = LocalB; AddressU = CLAMP; AddressV = CLAMP; MinFilter = LINEAR; MagFilter = LINEAR; };
static const float2 texelSize = float2(BUFFER_RCP_WIDTH, BUFFER_RCP_HEIGHT);
float gray(float3 c) { return dot(c,float3(0.2126,0.7152,0.0722)); }
float3 pixel(float2 uv) { return tex2D(InputColor,uv).rgb; }
void Fullscreen(uint id : SV_VertexID, out float4 pos : SV_Position, out float2 uv : TEXCOORD)
{
    uv = float2((id << 1) & 2, id & 2);
    pos = float4(uv * float2(2.0,-2.0) + float2(-1.0,1.0),0.0,1.0);
}
// Track local average luminance separately from the highlight energy.
float4 GatherLight(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    float2 d = texelSize;
    float3 c = (pixel(uv+d) + pixel(uv-d) + pixel(uv+float2(d.x,-d.y)) + pixel(uv+float2(-d.x,d.y))) * 0.25;
    float l = gray(c);
    return float4(c*c*smoothstep(0.58,0.96,l),l);
}
float4 Spread(float2 uv,float2 stepUV,sampler2D img)
{
    float4 a = tex2D(img,uv) * 0.227027;
    a += (tex2D(img,uv+stepUV*1.384615)+tex2D(img,uv-stepUV*1.384615))*0.316216;
    a += (tex2D(img,uv+stepUV*3.230769)+tex2D(img,uv-stepUV*3.230769))*0.070270;
    return a;
}
float4 SpreadX(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    return Spread(uv,float2(0.0039,0.0),BufA);
}
float4 SpreadY(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    return Spread(uv,float2(0.0,0.0039*BUFFER_WIDTH/BUFFER_HEIGHT),BufB);
}
float4 Finish(float4 pos : SV_Position, float2 uv : TEXCOORD) : SV_Target
{
    float4 base = tex2D(InputColor,uv);
    float3 c = base.rgb;
    float2 dx = float2(texelSize.x,0.0);
    float2 dy = float2(0.0,texelSize.y);
    float3 n = pixel(uv-dy), s = pixel(uv+dy), e = pixel(uv+dx), w = pixel(uv-dx);
    float y = gray(c), yn = gray(n), ys = gray(s), ye = gray(e), yw = gray(w);
    float lo = min(y,min(min(yn,ys),min(ye,yw)));
    float hi = max(y,max(max(yn,ys),max(ye,yw)));
    float rangeY = hi - lo;
    float4 localLight = tex2D(BufA,uv);
    float3 blur = (n+s+e+w)*0.25;
    float detail = y-gray(blur);
    // Filter along diagonal edges. Protect thin UI elements and isolated highlights.
    float2 tangent = float2(ys-yn,yw-ye);
    tangent /= max(0.015,length(tangent));
    float diagonal = 2.0 * abs(tangent.x*tangent.y);
    float2 direction = tangent * texelSize * 0.64;
    float3 smoothEdge = (pixel(uv-direction)+pixel(uv+direction))*0.5;
    float edgeFactor = smoothstep(0.065,0.26,rangeY)*diagonal*(1.0-smoothstep(0.32,0.66,rangeY));
    c = lerp(c,smoothEdge,Edge*edgeFactor);
    float textureWeight = smoothstep(0.012,0.064,rangeY)*(1.0-smoothstep(0.18,0.48,rangeY));
    float sharpen = clamp(detail*Detail*1.20,-0.032,0.032)*textureWeight;
    float t = saturate(y);
    float mid = 4.0*t*(1.0-t);
    float active = smoothstep(0.018,0.13,t)*(1.0-smoothstep(0.85,0.995,t));
    float clarity = Contrast*0.32*clamp(y-localLight.a,-0.18,0.18);
    float lift = Shadow*0.078*(1.0-smoothstep(0.12,0.53,t));
    float curve = (t-0.46)*mid*0.123;
    c += sharpen + (clarity+lift+curve)*active;
    float chroma = max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
    float satMask = 1.0-smoothstep(0.1,0.55,chroma);
    c += (c-gray(c))*ColorBoost*0.36*satMask*active;
    float3 steel = float3(-0.020,0.005,0.029);
    float3 lamp = float3(0.030,0.009,-0.021);
    c += lerp(steel,lamp,smoothstep(0.26,0.79,t))*Grade*active*(0.44+0.56*satMask);
    // Keep hot cores and deep black stable. No letterbox, vignette or grain.
    c += Light*0.285*localLight.rgb*(1.0-saturate(c))*smoothstep(0.008,0.10,y);
    float protect = smoothstep(0.50,0.94,rangeY);
    return float4(lerp(base.rgb,saturate(c),Amount*(1.0-0.78*protect)),base.a);
}
technique BlueHour < ui_label = "CrewPlus | Blue Hour"; ui_tooltip = "Toggle with Scroll Lock. Adjust Master blend to taste."; >
{
    pass Downsample { VertexShader = Fullscreen; PixelShader = GatherLight; RenderTarget = LocalA; }
    pass Horizontal { VertexShader = Fullscreen; PixelShader = SpreadX; RenderTarget = LocalB; }
    pass Vertical { VertexShader = Fullscreen; PixelShader = SpreadY; RenderTarget = LocalA; }
    pass Composite { VertexShader = Fullscreen; PixelShader = Finish; }
}
