#[compute]
#version 450
layout(local_size_x = 32,local_size_y = 32,local_size_z = 1)in;
layout(rgba32f,set=0,binding = 2)uniform image2D image;
layout(rgba32f,set=0,binding = 0)uniform image2D image2;

void main(){
    ivec2 coord = ivec2(gl_GlobalInvocationID.xy);
    vec4 one = imageLoad(image, coord);
    vec4 two = imageLoad(image2, coord);
    vec4 three = (one + two) / 2;
    imageStore(image,coord,three);
} 

