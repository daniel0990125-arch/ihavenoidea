#[compute]
#version 450

layout(local_size_x = 32, local_size_y = 32, local_size_z = 1) in ; // workgroup layout

layout(rgba32f, set = 0, binding = 2) uniform image2D image;

layout(std430, set = 2, binding = 0) buffer buffer_vars {
    float add_number;
};

void main(){
    ivec2 coord = ivec2(gl_GlobalInvocationID.xy);
    float result = imageLoad(image, coord).x;
    imageStore(image, coord, vec4(result + add_number, 0.0, 0.0, 0.0));
}
