Shader "Custom/WaterCupLiquid"
{
    Properties
    {
        [Header(Base)]
        _Color ("液体颜色", Color) = (0.2, 0.6, 0.9, 0.7)
        _MainTex ("液体纹理 (RGB)", 2D) = "white" {}

        [Header(Wave)]
        _WaveSpeed ("波动速度", Range(0.1, 5)) = 1.5
        _WaveStrength ("波动强度", Range(0, 0.1)) = 0.02
        _WaveFrequency ("波动频率", Range(1, 20)) = 8
        
        [Header(Refraction)]
        _RefractionStrength ("折射强度", Range(0, 0.1)) = 0.02
        _RefractionSpeed ("折射流动速度", Range(0, 5)) = 1.0
        
        [Header(Fresnel)]
        _FresnelPower ("菲涅尔强度", Range(0.1, 10)) = 3.0
        _FresnelColor ("菲涅尔颜色", Color) = (0.5, 0.8, 1, 1)
        _FresnelOpacity ("菲涅尔透明度", Range(0, 1)) = 0.3
        
        [Header(Foam)]
        _FoamColor ("泡沫颜色", Color) = (1, 1, 1, 1)
        _FoamWidth ("泡沫宽度", Range(0, 0.3)) = 0.05
        _FoamNoiseScale ("泡沫噪点缩放", Range(1, 50)) = 20
        _FoamSpeed ("泡沫流动速度", Range(0, 5)) = 0.5
        
        [Header(DepthFade)]
        _DepthFadeDistance ("深度渐变距离", Range(0.01, 2)) = 0.3
        _DepthOpacity ("深度透明度", Range(0, 1)) = 0.5
    }

    SubShader
    {
        Tags 
        { 
            "RenderType" = "Transparent" 
            "RenderPipeline" = "UniversalPipeline"
            "Queue" = "Transparent"
            "IgnoreProjector" = "True"
        }
        LOD 200

        Pass
        {
            Name "ForwardLit"
            Tags { "LightMode" = "UniversalForward" }
            
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            Cull Off

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Lighting.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                float3 normalOS : NORMAL;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float2 uv : TEXCOORD0;
                float4 positionNDC : TEXCOORD1;
                float3 positionWS : TEXCOORD2;
                float3 normalWS : TEXCOORD3;
                float3 viewDirWS : TEXCOORD4;
                float4 screenPos : TEXCOORD5;
            };

            TEXTURE2D(_MainTex);
            SAMPLER(sampler_MainTex);
            TEXTURE2D(_CameraOpaqueTexture);
            SAMPLER(sampler_CameraOpaqueTexture);

            CBUFFER_START(UnityPerMaterial)
                float4 _Color;
                float4 _MainTex_ST;
                float _WaveSpeed;
                float _WaveStrength;
                float _WaveFrequency;
                float _RefractionStrength;
                float _RefractionSpeed;
                float _FresnelPower;
                float4 _FresnelColor;
                float _FresnelOpacity;
                float4 _FoamColor;
                float _FoamWidth;
                float _FoamNoiseScale;
                float _FoamSpeed;
                float _DepthFadeDistance;
                float _DepthOpacity;
            CBUFFER_END

            // 简易伪随机哈希
            float Hash(float2 p)
            {
                return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
            }

            // 值噪声
            float ValueNoise(float2 p)
            {
                float2 i = floor(p);
                float2 f = frac(p);
                f = f * f * (3.0 - 2.0 * f);

                float a = Hash(i);
                float b = Hash(i + float2(1.0, 0.0));
                float c = Hash(i + float2(0.0, 1.0));
                float d = Hash(i + float2(1.0, 1.0));

                return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
            }

            // 简易FBM噪声（多层叠加）
            float FBM(float2 p)
            {
                float value = 0.0;
                float amplitude = 0.5;
                float frequency = 1.0;
                float2 shift = float2(0.0, 0.0);

                for (int i = 0; i < 4; i++)
                {
                    value += amplitude * ValueNoise(p * frequency + shift);
                    shift += float2(0.5, 0.5);
                    frequency *= 2.0;
                    amplitude *= 0.5;
                }
                return value;
            }

            Varyings vert(Attributes input)
            {
                Varyings output;

                // ===== 顶点波动动画 =====
                float3 posOS = input.positionOS.xyz;
                float time = _Time.y * _WaveSpeed;

                // 多层正弦波叠加模拟液面波动
                float wave = sin(posOS.x * _WaveFrequency + time) * _WaveStrength;
                wave += sin(posOS.z * _WaveFrequency * 1.3 + time * 0.7) * _WaveStrength * 0.8;
                wave += sin(posOS.x * _WaveFrequency * 2.1 + time * 1.3) * _WaveStrength * 0.5;
                wave += cos(posOS.z * _WaveFrequency * 1.7 - time * 0.6) * _WaveStrength * 0.4;

                // 泡沫扰动（边缘更活跃）
                float foamNoise = ValueNoise(posOS.xz * _FoamNoiseScale + time * _FoamSpeed) * _WaveStrength * 0.5;
                wave += foamNoise;

                // 只在Y轴方向位移（液面上下波动）
                posOS.y += wave;

                VertexPositionInputs vertexInput = GetVertexPositionInputs(posOS);
                VertexNormalInputs normalInput = GetVertexNormalInputs(input.normalOS);

                output.positionCS = vertexInput.positionCS;
                output.positionWS = vertexInput.positionWS;
                output.positionNDC = vertexInput.positionNDC;
                output.normalWS = normalInput.normalWS;
                output.viewDirWS = GetWorldSpaceViewDir(vertexInput.positionWS);
                output.uv = TRANSFORM_TEX(input.uv, _MainTex);
                output.screenPos = ComputeScreenPos(output.positionCS);

                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                float time = _Time.y;

                // ===== 折射UV偏移 =====
                float2 refractionUV = input.screenPos.xy / input.screenPos.w;
                float2 distortion = float2(
                    FBM(input.uv * 5.0 + time * _RefractionSpeed * 0.5) - 0.5,
                    FBM(input.uv * 5.0 + time * _RefractionSpeed * 0.5 + float2(1.0, 2.0)) - 0.5
                ) * _RefractionStrength;

                float2 distortedUV = refractionUV + distortion;

                // ===== 采样屏幕折射颜色 =====
                half3 refractedColor = SAMPLE_TEXTURE2D(_CameraOpaqueTexture, sampler_CameraOpaqueTexture, distortedUV).rgb;

                // ===== 液体基础颜色 =====
                half4 mainTex = SAMPLE_TEXTURE2D(_MainTex, sampler_MainTex, input.uv + distortion * 5.0);
                half3 liquidColor = mainTex.rgb * _Color.rgb;

                // ===== 菲涅尔效果 =====
                float3 normalWS = normalize(input.normalWS);
                float3 viewDirWS = normalize(input.viewDirWS);
                float fresnel = 1.0 - saturate(dot(normalWS, viewDirWS));
                fresnel = pow(fresnel, _FresnelPower);
                
                // 菲涅尔随时间微动
                fresnel *= 1.0 + sin(time * 2.0) * 0.1;

                half3 fresnelContrib = _FresnelColor.rgb * fresnel * _FresnelOpacity;

                // ===== 泡沫边缘 =====
                float foamNoise = FBM(input.uv * _FoamNoiseScale + time * _FoamSpeed);
                float foamEdge = smoothstep(_FoamWidth, _FoamWidth + 0.05, fresnel);
                float foamPattern = foamEdge * (0.5 + 0.5 * foamNoise);
                half3 foamContrib = _FoamColor.rgb * foamPattern * _FoamColor.a;

                // ===== 深度渐变（液体浅处更透，深处更浓）=====
                float depthFade = saturate(fresnel * _DepthFadeDistance * 10.0);
                float depthAlpha = lerp(0.3, _DepthOpacity, depthFade);

                // ===== 组合最终颜色 =====
                half3 finalColor = lerp(refractedColor, liquidColor, _Color.a);
                finalColor += fresnelContrib;
                finalColor = lerp(finalColor, foamContrib, foamPattern);

                // 基础Alpha = 液体不透明度
                float alpha = _Color.a;
                alpha = max(alpha, depthAlpha);
                alpha = saturate(alpha + foamPattern * 0.3);

                return half4(finalColor, alpha);
            }
            ENDHLSL
        }
    }
    FallBack "Universal Render Pipeline/Unlit"
}
