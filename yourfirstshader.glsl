#[compute]
#version 450
layout(local_size_x = 16,local_size_y = 16,local_size_z = 1)in;
layout(rgba32f,set=0,binding = 0)uniform image2D image;
void main(){
    ivec2 coord=ivec2(gl_GlobalInvocationID.xy);
    imageStore(image,coord,vec4(1.0,0.0,0.0,0.0));
}

