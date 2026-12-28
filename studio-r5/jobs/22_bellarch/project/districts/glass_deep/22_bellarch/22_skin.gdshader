shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// R 通道是石纹，G 通道是高频纤维，B 通道是分层沉积。
uniform sampler2D handprint : repeat_enable, filter_linear_mipmap;
uniform float dusk : hint_range(0.0,1.0) = 0.0;
uniform float tide = 0.0;
uniform bool spare = false;
uniform bool feast = false;
varying vec3 dye;
varying flat float craft;
varying vec3 bench;
varying float glint;

void vertex() {
    dye = COLOR.rgb;
    craft = floor(COLOR.a * 255.0 + 0.5);
    bench = VERTEX;
    glint = 0.0;
    if (craft == 9.0) {
        float a = VERTEX.x * 1.05 + VERTEX.z * 0.36 + tide * 1.55;
        float b = VERTEX.z * 0.92 - tide * 1.25;
        VERTEX.y += 0.060 * sin(a) + 0.041 * sin(b);
        NORMAL = normalize(vec3(-0.063*cos(a), 1.0, -0.0216*cos(a)-0.0377*cos(b)));
        glint = pow(max(0.0,cos(a)*sin(b)),3.0);
    } else if (craft == 5.0) {
        VERTEX.x += 0.015 * sin(tide * 1.7 + VERTEX.y * 3.9 + VERTEX.z);
    }
}

void fragment() {
    vec2 st = UV;
    vec3 pigment = dye;
    vec3 ortho = bench * 0.124;
    vec2 vein = vec2(ortho.x+ortho.z*0.62,ortho.y+ortho.z*0.23);
    int kind = int(craft);
    bool mineral = kind == 4 || kind == 7 || kind == 12;
    vec3 fleck = texture(handprint, mineral ? vein : st*0.37).rgb;
    vec3 fibre = fleck;
    if (!spare) {
        fibre = texture(handprint, mineral ? vein*4.33 : st*vec2(0.48,2.87)).rgb;
    }
    float patina = 0.0;
    float matte = 0.74;
    float metal = 0.0;
    float light = 0.0;
    float cut = 0.0;
    if (kind == 0 || kind == 1) {
        // 轴向木理，虫眼和漆皮细裂。
        float grain = sin((st.y + fleck.r * 0.098 + fibre.b * .015)*151.0);
        float line = smoothstep(.68,.96,grain);
        cut = .075*line + .11*fibre.g;
        pigment *= .86 + .24*fleck.r + .11*fibre.r - cut;
        pigment = mix(pigment,vec3(.33,.175,.098),smoothstep(.82,.87,fleck.b)*.49);
        matte = kind == 1 ? .34 + .08*fibre.g : .61;
    } else if (kind == 2 || kind == 3 || kind == 15) {
        patina = smoothstep(.37,.72,fleck.r*.61+fibre.b*.42);
        if (kind == 2) {
            pigment = mix(pigment,vec3(.25,.50,.422),patina*.41);
        } else if (kind == 3) {
            pigment = mix(pigment,vec3(.68,.506,.244),.48*smoothstep(.64,.88,fibre.r));
        }
        pigment *= .9+.18*fibre.g;
        metal = kind == 15 ? .62 : .56-.22*patina;
        matte = .26+.25*patina;
    } else if (mineral) {
        float bed = smoothstep(.15,.91,sin(bench.y*3.1 + fleck.r*5.3 + fibre.r*.84));
        float silver = 1.0-smoothstep(.012,.048,abs(fleck.b-.345+fibre.g*.06));
        pigment *= .62 + .33*fleck.r + .16*bed + .16*fibre.g;
        pigment += vec3(.069,.092,.079)*silver;
        float wet = smoothstep(.49,.75,fleck.r+.13*fibre.b);
        matte = mix(.9,.29,wet);
        pigment = mix(pigment,pigment*vec3(.62,.87,.93),wet*.65);
        if (kind == 12) {
            light = .45 + .19*sin(bench.y*1.6+tide*.73);
        }
    } else if (kind == 5 || kind == 11) {
        float spin = sin((st.x*1.22+st.y*1.94)*74.0);
        pigment *= .83+.11*fibre.g+.051*spin+.079*fleck.r;
        matte = .92;
    } else if (kind == 6) {
        light = (1.1 + dusk*.59 + (feast ? .11 : 0.0)) * (.953+.032*sin(tide*3.1+bench.y*3.2)+.051*fibre.g);
        matte = .41;
    } else if (kind == 8 || kind == 10) {
        matte = kind == 8 ? .245 : .68;
        pigment *= .9+.14*fibre.r;
    } else if (kind == 9) {
        vec2 s = bench.xz*vec2(.065,.056);
        float current = texture(handprint,s+vec2(.023,-.07)*tide).r;
        float wake = 1.0-smoothstep(.02,.058,abs(current-fleck.r+glint*.17));
        pigment = mix(pigment,vec3(.25,.69,.64),.48*current+.26*wake+.27*glint);
        pigment += .12*glint*vec3(1.0,.87,.58);
        metal = .29;
        light = .059+.21*glint;
        matte = .187;
    } else if (kind == 13) {
        pigment *= .96 + .04*sin(tide*2.1);
        light = .16;
        matte = .12;
    }
    if (!FRONT_FACING) {
        NORMAL = -NORMAL;
    }
    // Compatibility 使用 sRGB 输出；也保留宿主切到线性渲染的分支。
    vec3 base = OUTPUT_IS_SRGB ? pigment : pow(max(vec3(0.0),pigment),vec3(2.2));
    ALBEDO = clamp(base,vec3(.003),vec3(.995));
    METALLIC = metal;
    ROUGHNESS = matte;
    SPECULAR = .38;
    EMISSION = base * (light + (.052 + dusk * .032) * (1.0-metal));
}
