// Atmosphere in premultiplied alpha, rendered to a small cached texture.
// Build with /usr/lib/qt6/bin/qsb --qt6 -o atmosphere.frag.qsb atmosphere.frag
#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 keyLight;
    vec4 fillLight;
    vec2 origin;
    float mode;
    float seconds;
    float aspect;
    float desktop;
};

float hash(vec2 p) {
    vec3 n = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
    n += dot(n, n.yzx + 33.33);
    return fract((n.x+n.y)*n.z);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f*f*(3.-2.*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float haze(vec2 p) {
    return .54*noise(p)+.28*noise(2.2*p)+.13*noise(4.6*p)+.05*noise(10.*p);
}
float g(float x) { return exp(-x*x); }

vec2 glintCenter(vec2 cell) {
    return .18 + .64 * vec2(hash(cell + 7.), hash(cell - 2.));
}

// Mocha's broad halos cross cell boundaries. Fade each one radially to
// zero within one cell radius so the 3x3 neighbourhood is sufficient.
float mochaLights(vec2 q) {
    vec2 base = floor(q), local = fract(q);
    float light = 0.;
    for (int j = -1; j <= 1; ++j) {
        for (int i = -1; i <= 1; ++i) {
            vec2 offset = vec2(i, j);
            vec2 cell = base + offset;
            float h = hash(cell);
            if (h <= .42) continue;
            float dist = length(local - offset - glintCenter(cell));
            if (dist >= 1.) continue;
            float r = dist / .23;
            float halo = .22 * g(r * .27) + .76 * g(r);
            light += smoothstep(.42, .93, h) * halo * (1. - smoothstep(.5, 1., dist));
        }
    }
    return light;
}

void main() {
    vec2 p = qt_TexCoord0;
    float x=p.x, y=p.y, t=seconds;
    vec2 uv=p-origin;
    float spot=g(uv.x*2.7)*g(uv.y*2.35);
    float cloud=haze(p*vec2(4,7)+vec2(.018*t,0));
    float a=0., b=0.;
    int m=int(mode);
    bool neonMenu = m==2 && desktop < .5;
    if (m==1) {
        float wind=haze(vec2(x*3.+t*.05,15.*y+cloud*1.7));
        a=g((y-.61+.07*x-.12*cloud)*6.)*wind*wind*.47;
        b=spot*cloud*.32+g((y-.28-.14*cloud)*9.)*wind*.13;
    } else if (m==2) {
        // The desktop gets two diffuse, stationary pools of light.
        // Leave sharp diagonals and rain to the theme picker.
        if (neonMenu) {
            float r=x+.48*y;
            a=.33*g((r-1.22)*6.)+.51*g((r-1.23)*180.)+.23*g((r-1.26)*80.);
            b=.29*g((r-.78)*7.)+.39*g((r-.79)*140.)+spot*.14;
        } else {
            a=.19*g((x-.84)*3.1)*g((y-.85)*2.8);
            b=.13*spot;
        }
    } else if (m==3) {
        float ray=haze(vec2(90.*uv.x/(y+1.5)+.07*t,1.3));
        a=(.19+ray*ray*ray*1.5)*g((uv.x+.32*uv.y)*3.)*(1.07-y)*(.5+cloud);
        b=spot*.36*cloud+.21*g((y-.84+.13*x)*7.)*cloud*cloud;
    } else if (m==4) {
        a=g(uv.y*6.)*(.09+cloud*.3);
        b=.2*g((x-.9)*4.)*cloud+.14*cloud*(1.-y);
    } else if (m==5) {
        a=g((x+.45*y-.9)*5.)*.13*cloud;
    } else if (m==6) {
        a=.36*g((x+.17*y-.86)*6.)*cloud*cloud;
        b=spot*cloud*.46;
    } else if (m==7) {
        a=g((y-1.1-.12*sin(13.*x))*3.)*(.14+.8*cloud*cloud);
        b=spot*.34*cloud;
    } else if (m==8) {
        float velvet = haze(vec2(13.*x-2.*y+.05*t,3.*y));
        a=.57*g((x-.19*y-.46)*4.)*velvet+.28*cloud*g((y-.87)*5.);
        b=spot*.45*velvet*velvet;
    } else if (m==9) {
        float r=x+.16*sin(6.*y+2.+.16*sin(t*.2))+.07*cloud;
        a=g((r-.64)*13.)*(.52+.4*cloud);
        b=g((r-.78)*8.)*.61;
    } else if (m==10) {
        a=.51*spot; b=.4*g((x-.78)*3.)*g((y-.64)*3.);
    } else if (m==11) {
        a=.13*max(0.,sin((x+y*.3)*7.));
    } else if (m==12) {
        a=.16*smoothstep(-.3,.4,sin((x-y*.29)*42.))*(1.-y);
    }
    if (m==10) {
        a += .13 * mochaLights(vec2(x * aspect, y + .008 * t) * 5.);
    } else if (neonMenu || (m!=2 && m!=5 && m<10)) {
        vec2 q=vec2(x*aspect,y);
        if (neonMenu) q.x+=q.y*.27;
        q.y+=t*(neonMenu?-.18:m==7?.05:m==4?-.024:.008);
        q*=m==1?9.:14.;
        vec2 cell=floor(q);
        float h=hash(cell);
        vec2 d=fract(q)-glintCenter(cell);
        if (neonMenu) d.y*=.12;
        if (m==7) d.y*=.4;
        float r=length(d)/(.012+.016*h);
        float glint=smoothstep(.42,.93,h)*(.22*g(r*.27)+.76*g(r));
        if (neonMenu) glint*=smoothstep(0.,.16,min(fract(q.y),1.-fract(q.y)));
        a+=glint*(m==1?.44:.68);
    }
    // Leave the band and the level indicators' contrast samples intact.
    float mask=smoothstep(.04,.12,y)*mix(1.,1.-smoothstep(.84,1.,x),desktop);
    float alpha=clamp(a+b,0.,.85)*mask*qt_Opacity;
    vec3 key=m==1?mix(keyLight.rgb,vec3(1.),.41):keyLight.rgb;
    fragColor=vec4((key*a+fillLight.rgb*b)/max(.0001,a+b)*alpha,alpha);
}
