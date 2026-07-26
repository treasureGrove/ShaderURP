Shader "TA/Basic Pixel Shader/URP Opaque"
{
    Properties{
        _base_color_map("Base Color Map", 2D) = "white" {}
        _base_orm_map("Base ORM Map", 2D) = "white" {}
        _base_normal_map("Base Normal Map", 2D) = "bump" {}
        _base_saturation("Base Saturation", Range(0, 10)) = 1
        _base_contrast("Base Contrast", Range(0, 10)) = 1
        _base_brightness("Base Brightness", Range(0, 10)) = 1
    }
    subshader{
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalRenderPipeline" }
        Pass{
            Name "GBuffer"
            Tags { "LightMode" = "UniversalGBuffer" }

            // -------------------------------------
            // Render State Commands
            ZWrite[_ZWrite]
            ZTest LEqual
            Cull[_Cull]

            HLSLPROGRAM
            #pragma vertex VertexInput
            #pragma fragment GbufferOutput
            #pragma target 4.5

            

        
            ENDHLSL
        }
    }
}