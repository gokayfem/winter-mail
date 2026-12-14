// Winter Mail  |  f : (x, y, t) -> (red, green, blue)
// x and y are centred on the optical axis, in units of picture height, y up.
// For 16:9 use [-8/9,8/9] x [-1/2,1/2]. Time is in seconds, looping every 30.
// Output is display RGB. GLSL ES 3.00, highp float and highp int.
// The only inputs are these three numbers. No global state or screen derivatives.
vec3 winterMail(vec3 xyt) {
    const float pi = 3.14159265359;
    const float tau = 6.28318530718;
    const vec3 X = vec3(1,0,0), Y = vec3(0,1,0), Z = vec3(0,0,1);
    const mat3 axialX = mat3(Y,Z,X), axialY = mat3(Z,X,Y);
    float t = mod(xyt.z,30.);
    float travel = (t-17.) * 9.633;
    float crank = .931 - t * (9.633/.82);
    float sprung = .008*sin(14.72*t) + .004*sin(23.8*t+.3);

    // All distances are metres in a coordinate system moving with the engine.
    // X along the track, Y upwards from the rail head, Z across the valley.
    vec3 eye, aim;
    float fov, shake;
    if (t<4.75) {
        float a=t/4.75, b=sin(pi*a);
        eye=vec3(-2.478+3.92*a-.238*b,.714-.467*b,3.087+1.212*a);
        aim=vec3(-1.842+1.339*a-.291*b,.748-.132*b,.948);
        fov=41.6+2.4*a; shake=.007;
    } else if(t<9.5) {
        float a=(t-4.75)/4.75;
        eye=vec3(2.773+9.77*a,1.54+6.54*a,9.333+1.327*sin(pi*a));
        aim=vec3(.062-.821*a,2.213+.211*a,0);
        fov=38.37-5.236*a; shake=.014;
    } else if(t<14.5) {
        float a=(t-9.5)/5.;
        eye=vec3(64.-43.*a,-33.+21.*a,49.5+31.5*a);
        aim=vec3(-2.-17.*a,-4.37+2.36*a,0);
        fov=29.4+5.9*a; shake=.003;
    } else if(t<18.25) {
        float a=(t-14.5)/3.75;
        a-=.073*sin(a*pi);
        eye=vec3(-23.338+20.421*a,2.632+2.013*a*a,4.137+2.934*a);
        aim=vec3(-28.402+25.72*a,2.749+.492*a,0);
        fov=32.4+6.8*a; shake=.014;
    } else if(t<22.75) {
        float a=(t-18.25)/4.5;
        eye=vec3(48.86-41.7*a,1.553+1.293*a,1.991+2.536*a);
        aim=vec3(1.91+1.014*a,2.42+.579*a,-.821+1.471*a);
        fov=8.81+21.8*pow(a,2.547); shake=.009;
    } else {
        float a=(t-22.75)/7.25;
        eye=vec3(-58.-97.*a,-11.+30.*a,68.+86.*a);
        aim=vec3(-21.-31.*a,-3.61+6.756*a,0);
        fov=34.9+6.1*a; shake=.003;
    }
    eye.y+=shake*(sin(4.37*t)+.387*sin(13.53*t)+.19*cos(t*21.36));
    aim.y+=shake*(.711*sin(3.74*t)+.42*sin(12.94*t));
    aim.z+=shake*cos(4.7*t);
    vec3 forward=normalize(aim-eye), right=normalize(cross(forward,Y)), up=cross(right,forward);
    float aperture=2.*tan(fov*pi/360.);
    vec3 ray=normalize(forward+aperture*(right*xyt.x+up*xyt.y));
    vec3 inv=1./mix(ray,vec3(.0000001),lessThan(abs(ray),vec3(.0000001)));
    vec3 origin=eye+travel*X;
    vec3 lamp=vec3(3.83,3.647+sprung,0.);
    vec3 stack=vec3(2.47,4.452+sprung,0.);
    const int iron=1, red=2, steel=3, chrome=4, brass=5, bronze=6, tyre=7, enamel=8;
    const int cab=9, coach=10, tender=11, snow=12, lampGlass=13, port=14, coal=15;
    const int door=16, pilot=17, rivets=18, rail=19, rod=20, hub=21, chimney=22;
    const int stone=23, vault=24, deck=25, planks=27, roof=28, pin=29;
    float depth=10000.;
    vec3 N=Y, local=vec3(0.), dim=vec3(1.);
    int surface=0;
    float edge=0., side=1.;

    // The viaduct is a slab minus a periodic row of open arch barrels.
    // First intersect its front, then solve for the exit from the air under
    // the arch. This also gives the shadowed soffit from below the bridge.
    vec3 low=(vec3(-345.,-118.,-2.72)-origin)*inv;
    vec3 high=(vec3(345.,-.29,2.72)-origin)*inv;
    vec3 enter=min(low,high), leave=max(low,high);
    float nearS=max(max(enter.x,enter.y),enter.z);
    float farS=min(min(leave.x,leave.y),leave.z);
    if(nearS>0. && nearS<farS) {
        vec3 v=origin+nearS*ray;
        vec2 b=vec2(mod(v.x,28.)-14.,v.y+16.17);
        if(v.y>-.31 || length(vec2(b.x,max(0.,b.y)))>=11.68) {
            depth=nearS;
            N=enter.y>enter.z?Y:Z;
            surface=N.y>.5?deck:stone;
        } else {
            float wall=(sign(ray.x)*11.68-b.x)*inv.x;
            float D=dot(ray.xy,ray.xy), k=dot(b,ray.xy);
            float disc=k*k+D*(11.68*11.68-dot(b,b));
            float arch=(-k+sqrt(max(0.,disc)))/max(D,.0000001);
            float e=10000.;
            if(disc>=0. && arch>=0. && b.y+ray.y*arch>=0.) e=arch;
            if(wall>0. && b.y+ray.y*wall<0.) e=min(e,wall);
            if(nearS+e<farS) {
                depth=nearS+e;
                vec2 u=b+e*ray.xy;
                N=-normalize(vec3(u.x,max(0.,u.y),0.));
                surface=vault;
            }
        }
    }
    vec3 sun=normalize(vec3(.95,.894,-.492));
    float key=1.;
    for(int path=0;path<2;path++) {
        bool shadow=path!=0;
        if(shadow && (surface==0 || surface==stone || surface==vault || dot(N,sun)<=0.)) break;
        vec3 ro=shadow ? eye+ray*depth+N*.002 : eye;
        vec3 rd=shadow ? sun : ray;
        vec3 ri=shadow ? 1./sun : inv;
        float limit=shadow?15.:depth;
        // Each bounded group describes a particular assembly. Disjoint pieces
        // can be skipped by intersecting the ray with its bounds first.
        for(int group=0; group<17; group++) {
            if(key<.5) break;
            vec3 c, extent;
            int count;
            float s=1., spin=crank, bx=0.;
            if(group==0) {c=vec3(-2.,1.04,0); extent=vec3(6.1,1.64,1.43); count=24;}
            else if(group==1) {c=vec3(-.82,3.14,0); extent=vec3(4.71,1.4,1.31); count=40;}
            else if(group==2) {c=vec3(3.85,2.25,0); extent=vec3(.68,1.91,1.42); count=55;}
            else if(group==3) {c=vec3(-6.23,2.89,0); extent=vec3(1.8,1.41,1.57); count=10;}
            else if(group<10) {
                s=group<7?1.:-1.;
                spin+=s<0.?pi*.5:0.;
                bx=-1.79*float((group-4)%3);
                c=vec3(bx,.82,s*.837); extent=vec3(.86,.86,.18); count=32;
            } else if(group<12) {
                s=group==10?1.:-1.; spin+=s<0.?pi*.5:0.;
                c=vec3(-.64,.89,s*1.075); extent=vec3(3.5,.66,.29); count=24;
            } else if(group==12) {c=vec3(-11.23,1.91,0); extent=vec3(3.44,1.94,1.48); count=14;}
            else if(group<16) {
                bx=-23.72-17.64*float(group-13);
                c=vec3(bx,2.01,0.); extent=vec3(8.89,2.14,1.56); count=20;
            } else {c=vec3(-travel,-.38,0); extent=vec3(345.,.4,3.02); count=10;}
            vec3 v=(c-ro)*ri, r=extent*abs(ri);
            vec3 lo=v-r, hi=v+r;
            float entry=max(max(lo.x,lo.y),max(lo.z,0.));
            if(entry>min(min(hi.x,hi.y),min(limit,hi.z))) continue;
            vec3 spoke=vec3(cos(spin),sin(spin),0.);
            vec3 pivot=vec3(-1.79,.82,0)+spoke*.318;
            for(int i=0;i<count;i++) {
                // Parameterization in local coordinates. A box stores half extents,
                // a drum its two radii and half length, an ellipsoid its semiaxes.
                vec3 o=vec3(0.), h=vec3(1.);
                mat3 basis=mat3(1.);
                int shape=0, m=iron;
                float bevel=.012;
                float a=float(i);

                if(group==0) {
                    // Frame, running boards, brake cylinders and two carrying axles.
                    if(i==0) {o=vec3(-2,1.279,0); h=vec3(5.98,.319,.635);}
                    else if(i==1) {o=vec3(-1.978,1.756,0); h=vec3(5.83,.073,1.275); m=rivets;}
                    else if(i==2) {o=vec3(-1.978,1.679,0); h=vec3(5.83,.021,1.256); m=red;}
                    else if(i==3) {o=vec3(-4.42,2.19,0); h=vec3(.93,.413,.918); m=enamel;}
                    else if(i<7) {o=vec3((a-6.)*1.79,.82,0); h=vec3(.159,0,.78); shape=1;}
                    else if(i<11) {
                        float w=i<9?.263:.563;
                        o=vec3(i<9?1.724:-5.96,w,(i%2==0?.776:-.776));
                        h=vec3(w,0.,.077); shape=1; m=tyre;
                    } else {
                        float signZ=i%2==0?-1.:1.;
                        if(i<13) {o=vec3(2.201,.828,1.061*signZ); h=vec3(.344,0,.432); basis=axialX; shape=1; m=steel;}
                        else if(i<15) {o=vec3(-2,1.226,.64*signZ); h=vec3(5.613,.089,.029); m=steel;}
                        else if(i<17) {o=vec3(1.75,.84,1.06*signZ); h=vec3(.289,0,.036); shape=1; basis=axialX;}
                        else if(i<19) {o=vec3(1.724,.302,.924*signZ); h=vec3(.204,.104,.123); m=rivets;}
                        else if(i<21) {o=vec3(1.724,.396,.648*signZ); h=vec3(.102,.272,.161);}
                        else if(i<23) {o=vec3(-5.96,.645,.613*signZ); h=vec3(.189,.49,.192);}
                        else {o=vec3(1.724,.263,0); h=vec3(.081,0,.947); shape=1; m=steel;}
                    }
                } else if(group==1) {
                    // Boiler, flared chimney, steam domes and hand rails.
                    shape=1; basis=axialX;
                    if(i==0) {o=vec3(-.91,2.656,0); h=vec3(.984,0,4.32); m=enamel;}
                    else if(i==1) {o=vec3(2.613,2.656,0); h=vec3(1.007,0,.844); m=iron;}
                    else if(i<9) {
                        o=vec3(-4.57+(a-2.)*1.073,2.656,0);
                        h=vec3(i==8?1.034:1.012,.947,.04); m=(i==2 || i==8)?bronze:steel;
                    } else if(i<14) {
                        basis=axialY;
                        if(i==9)  {o=vec3(2.47,3.591,0); h=vec3(.56,.188,.56); shape=2;}
                        if(i==10) {o=vec3(2.47,3.96,0); h=vec3(.29,.23,.34); m=chimney;}
                        if(i==11) {o=vec3(2.47,4.31,0); h=vec3(.351,.249,.094); m=chimney;}
                        if(i==12) {o=vec3(2.47,4.398,0); h=vec3(.412,.301,.054); m=steel;}
                        if(i==13) {o=vec3(2.47,4.276,0); h=vec3(.365,.313,.018); m=bronze;}
                        if(shape==2) basis=mat3(1.);
                    } else if(i<22) {
                        float x=i<18?-.38:-2.825; basis=axialY;
                        int j=(i-14)%4;
                        if(j==0) {o=vec3(x,3.62,0); h=vec3(.568,.568,.142); shape=2;}
                        if(j==1) {o=vec3(x,3.815,0); h=vec3(.399,0,.179); m=enamel;}
                        if(j==2) {o=vec3(x,4.,0); h=vec3(.399,.399,.164); shape=2; m=enamel;}
                        if(j==3) {o=vec3(x,3.99,0); h=vec3(.409,.35,.023); m=bronze;}
                    } else if(i<26) {
                        o=vec3(-3.884,3.8,(a-23.5)*.32); h=vec3(.082,0,.301); m=brass; basis=axialY;
                    } else {
                        float signZ=i%2==0?1.:-1.;
                        if(i<32) {
                            o=vec3(-1.065,2.03+.109*floor((a-26.)*.5),signZ*.976);
                            h=vec3(i>29?.024:.037,0.,3.935); if(i>29) m=bronze;
                        } else if(i<34) {
                            o=vec3(-.899,2.871,signZ*1.125); h=vec3(.032,0.,4.44); m=chrome;
                        } else if(i<36) {
                            o=vec3(3.532,2.339,signZ*1.125); h=vec3(.032,0.,.532); m=steel; basis=axialY;
                        } else if(i<38) {
                            o=vec3(1.238,2.242,signZ*1.066); h=vec3(.198,0.,.406); m=rivets; basis=axialY;
                        } else {
                            o=vec3(2.553,2.234,signZ*1.108); h=vec3(.125,0.,.368); m=steel; basis=axialY;
                        }
                    }
                    o.y+=sprung;
                } else if(group==2) {
                    // Smoke-box door, dog wheel, lamp reflectors, buffer beam and pilot.
                    shape=1; basis=axialX; o=vec3(3.487,2.656,0);
                    if(i==0) {h=vec3(1.015,0,.09); m=door;}
                    else if(i==1) {o.x=3.591; h=vec3(.855,.786,.043); m=steel;}
                    else if(i==2) {o.x=3.57; h=vec3(.812,.812,.171); shape=2; m=door;}
                    else if(i==3) {o.x=3.811; h=vec3(.081,0,.131); m=brass;}
                    else if(i==4) {o.x=3.899; h=vec3(.315,.278,.023); m=steel;}
                    else if(i<8) {
                        float b=a*pi/3.; vec3 d=cos(b)*Y+sin(b)*Z;
                        o.x=3.899; shape=0; basis=mat3(d,cross(X,d),X); h=vec3(.294,.017,.016); m=chrome;
                    } else if(i<10) {
                        o+=vec3(.218,i==8?.389:-.389,.422); shape=0; basis=mat3(1.); h=vec3(.05,.046,.459); m=rivets;
                    } else if(i<13) {
                        o.y=3.647;
                        if(i==10) {o.x=3.593; h=vec3(.318,0,.186); m=iron;}
                        if(i==11) {o.x=3.782; h=vec3(.304,.247,.038); m=bronze;}
                        if(i==12) {o.x=3.787; h=vec3(.251,.251,.046); shape=2; m=lampGlass;}
                    } else if(i<15) {
                        shape=0; basis=mat3(1.);
                        if(i==13) {o=vec3(3.718,1.391,0); h=vec3(.161,.207,1.356); m=pilot;}
                        else {o=vec3(3.941,1.332,0); h=vec3(.195,.143,.151);}
                    } else if(i<25) {
                        float signZ=i%2==0?1.:-1.;
                        if(i<17) {o=vec3(4.069,1.36,signZ*.879); h=vec3(.146,0,.268); m=steel;}
                        else if(i<19) {o=vec3(4.321,1.36,signZ*.879); h=vec3(.243,0,.062);}
                        else if(i<21) {o=vec3(3.723,2.019,signZ*1.034); h=vec3(.169,0,.116);}
                        else if(i<23) {o=vec3(3.845,2.019,signZ*1.034); h=vec3(.155,.119,.029); m=bronze;}
                        else {o=vec3(3.859,2.019,signZ*1.034); h=vec3(.121,.121,.031); shape=2; m=port;}
                    } else if(i<42) {
                        float z=(a-33.)*.163, dx=.246-.178*abs(z);
                        vec3 slope=normalize(vec3(-dx,.35,0.));
                        shape=0; basis=mat3(cross(slope,Z),slope,Z);
                        o=vec3(3.711+dx,.858,z); h=vec3(.043,length(vec2(dx,.35)),.037); m=steel;
                    } else if(i<44) {
                        float signZ=i==42?1.:-1.;
                        vec3 slope=normalize(vec3(-.41,0,signZ));
                        shape=0; basis=mat3(cross(Y,slope),Y,slope);
                        o=vec3(3.944,.548,signZ*.654); h=vec3(.095,.081,.737);
                    } else if(i<48) {
                        float signZ=i%2==0?-1.:1.;
                        if(i<46) {o=vec3(4.082,1.225,.378*signZ); h=vec3(.047,0,.211); basis=axialY;}
                        else {o=vec3(3.931,1.423,.378*signZ); h=vec3(.062,0,.197); m=steel;}
                    } else if(i<51) {
                        o=vec3(4.196,1.314-(a-48.)*.134,0.); basis=i==49?mat3(1.):axialX;
                        h=vec3(.104,.074,.019); m=steel;
                    } else if(i<53) {
                        float signZ=i%2==0?-1.:1.;
                        o=vec3(3.719,1.884,signZ*1.034); h=vec3(.092,0,.104); basis=axialY;
                    } else {
                        float signZ=i%2==0?-1.:1.;
                        o=vec3(4.041,1.514,signZ*.886); h=vec3(.196,.052,.096); shape=2; basis=mat3(1.); m=snow;
                    }
                    o.y+=sprung;
                } else if(group==3) {
                    if(i==0) {o=vec3(-6.218,2.871,0); h=vec3(1.438,1.06,1.291); m=cab;}
                    else if(i==1) {o=vec3(-6.26,3.952,0); h=vec3(1.69,.084,1.528); m=iron;}
                    else if(i==2) {o=vec3(-6.26,4.033,0); h=vec3(1.67,.071,1.522); m=roof;}
                    else {
                        float signZ=i%2==0?1.:-1.;
                        if(i<5) {o=vec3(-4.719,3.441,signZ*1.028); h=vec3(.249,.199,.073); basis=axialX; shape=1; m=brass;}
                        else if(i<7) {o=vec3(-4.708,3.441,signZ*1.028); h=vec3(.201,0,.031); basis=axialX; shape=1; m=port;}
                        else if(i<9) {o=vec3(-7.518,2.735,signZ*1.404); h=vec3(.031,0,1.002); basis=axialY; shape=1; m=chrome;}
                        else {o=vec3(-6.216,2.682,0); h=vec3(1.44,.026,1.336); m=bronze;}
                    }
                    o.y+=sprung;

                } else if(group<10) {
                    // Six drivers. The two sides are a quarter-turn apart.
                    // The angular speed follows directly from wheel/rail contact.
                    o=vec3(bx,.82,s*.776); shape=1; m=red;
                    basis=mat3(spoke,cross(Z,spoke),Z);
                    if(i==0) {h=vec3(.82,.745,.066); m=tyre; bevel=.006;}
                    else if(i==1) {h=vec3(.752,.66,.059); bevel=.014;}
                    else if(i==2) {o.z-=s*.071; h=vec3(.854,.766,.012); m=steel;}
                    else if(i==3) {h=vec3(.208,0,.085); bevel=.019;}
                    else if(i==4) {o.z+=s*.095; h=vec3(.144,0,.028); m=hub;}
                    else if(i==5) {o.z+=s*.128; h=vec3(.076,0,.021); m=pin;}
                    else if(i==6) {o+=.318*spoke; h=vec3(.147,0,.092);}
                    else if(i==7) {o+=.318*spoke+.119*s*Z; h=vec3(.118,0,.051); m=iron;}
                    else if(i==8) {o+=.242*spoke; h=vec3(.145,.109,.071); shape=0;}
                    else if(i==9) {o+=.318*spoke+.181*s*Z; h=vec3(.087,0,.076); m=chrome;}
                    else if(i<16) {
                        float theta=spin+pi+(a-12.5)*.27;
                        vec3 d=vec3(cos(theta),sin(theta),0);
                        o+=.584*d; shape=0; basis=mat3(d,cross(Z,d),Z);
                        h=vec3(.094,.092,.068); bevel=.008;
                    } else {
                        float theta=spin+(a-16.)*pi/8.;
                        vec3 d=vec3(cos(theta),sin(theta),0);
                        o+=.424*d; shape=0; basis=mat3(d,cross(Z,d),Z);
                        h=vec3(.274,.034,.046); bevel=.022;
                    }
                } else if(group<12) {
                    // A rigid 3.47 m main rod and a crosshead constrained to y=.82.
                    float dy=.82-pivot.y;
                    float dx=sqrt(3.47*3.47-dy*dy);
                    vec3 axis=vec3(dx,dy,0.)/3.47;
                    vec3 end=pivot+3.47*axis;
                    m=steel;
                    if(i==0) {o=pivot+.967*s*Z; h=vec3(1.79,.062,.038); m=rod;}
                    else if(i==1) {
                        o=pivot+1.735*axis+1.161*s*Z; basis=mat3(axis,cross(Z,axis),Z);
                        h=vec3(1.735,.082,.048); m=rod; bevel=.016;
                    } else if(i==2) {o=end+1.012*s*Z; h=vec3(.197,.136,.085); m=rivets;}
                    else if(i==3) {o=end+1.161*s*Z; shape=1; h=vec3(.119,0,.089); m=hub;}
                    else if(i==4) {o=vec3(1.267,.82,1.012*s); h=vec3(.053,0,.59); shape=1; basis=axialX; m=chrome;}
                    else if(i<7) {o=vec3(1.113,i==5?.658:.982,1.021*s); h=vec3(.682,.023,.114); m=iron;}
                    else if(i<10) {
                        o=pivot+s*1.161*Z; shape=1;
                        if(i==7) {h=vec3(.18,0,.086); m=steel;}
                        if(i==8) {o.z+=s*.086; h=vec3(.142,.086,.018); m=bronze;}
                        if(i==9) {o.z+=s*.11; h=vec3(.091,0,.043); m=pin;}
                    } else if(i<22) {
                        o=pivot+X*(floor((a-10.)/4.)-1.)*1.79+.967*s*Z;
                        shape=1; int j=(i-10)%4;
                        if(j==0) {h=vec3(.152,0,.056); m=hub;}
                        if(j==1) {o.z+=s*.053; h=vec3(.123,.081,.018); m=bronze;}
                        if(j==2) {o.z+=s*.079; h=vec3(.082,0,.042); m=pin;}
                        if(j==3) {o.y+=.155; h=vec3(.03,0,.048); m=brass; basis=axialY;}
                    } else {
                        o=pivot+vec3(i==22?-.218:.218,0,1.163*s); h=vec3(.037,.097,.064); m=hub;
                    }
                } else if(group==12) {
                    if(i==0) {o=vec3(-11.23,1.261,0); h=vec3(3.334,.26,1.245);}
                    else if(i==1) {o=vec3(-11.23,2.183,0); h=vec3(3.234,.886,1.361); m=tender;}
                    else if(i==2) {o=vec3(-11.23,3.009,0); h=vec3(3.031,.583,1.233); shape=2; m=coal;}
                    else if(i==3) {o=vec3(-11.23,3.081,0); h=vec3(3.24,.027,1.401); m=steel;}
                    else if(i<6) {o=vec3(i==4?-9.466:-13.04,.674,0); h=vec3(1.16,.194,1.018);}
                    else {
                        float u=i<10?-9.466:-13.04;
                        o=vec3(u+(i%4<2?-.689:.689),.452,i%2==0?.776:-.776);
                        h=vec3(.452,0,.084); shape=1; m=tyre;
                    }
                } else if(group<16) {
                    float bounce=.013*sin(9.1*t+bx)+.008*sin(t*14.71+bx*3.);
                    if(i==0) {o=vec3(bx,1.06,0); h=vec3(8.445,.173,1.326);}
                    else if(i==1) {o=vec3(bx,.775,0); h=vec3(3.621,.269,.99);}
                    else if(i==2) {o=vec3(bx,2.43+bounce,0); h=vec3(8.4,1.206,1.394); m=coach;}
                    else if(i==3) {o=vec3(bx,3.64+bounce,0); h=vec3(8.51,.081,1.482); m=iron;}
                    else if(i==4) {o=vec3(bx,3.786+bounce,0); h=vec3(8.453,.088,1.471); m=roof;}
                    else if(i==5) {o=vec3(bx,2.291+bounce,0); h=vec3(8.35,.028,1.432); m=bronze;}
                    else if(i<8) {o=vec3(bx+(i==6?-8.574:8.574),2.365,0); h=vec3(.282,1.269,.946);}
                    else if(i<10) {o=vec3(bx+(i==8?-5.459:5.459),.673,0); h=vec3(1.18,.166,1.062);}
                    else if(i<12) {o=vec3(bx+(i==10?-7.533:7.533),2.415,1.46); h=vec3(.027,0,1.014); m=chrome; shape=1; basis=axialY;}
                    else {
                        o=vec3(bx+(i<16?-5.459:5.459)+(i%4<2?-.689:.689),.452,i%2==0?.776:-.776);
                        h=vec3(.452,0.,.084); shape=1; m=tyre;
                    }
                } else {
                    float z=i%2==0?.765:-.765;
                    if(i<2) {o=vec3(-travel,-.027,z); h=vec3(345,.027,.041); m=rail; bevel=.007;}
                    else if(i<4) {o=vec3(-travel,-.086,z); h=vec3(345,.042,.016); m=steel;}
                    else if(i<6) {o=vec3(-travel,-.145,z); h=vec3(345,.016,.076); m=steel;}
                    else if(i==6) {o=vec3(-travel,-.227,0); h=vec3(345,.068,1.212); m=planks;}
                    else if(i==7) {o=vec3(-travel,-.517,0); h=vec3(345,.26,2.907); m=stone;}
                    else {o=vec3(-travel,-.228,z*2.578); h=vec3(345,.101,.923); m=snow;}
                }

                // Transform the ray into the primitive's orthonormal frame.
                // Work at closest approach to avoid subtracting two large squared
                // distances when a small fitting is seen from across the valley.
                vec3 q=(ro-o)*basis, d=rd*basis;
                float hit=limit;
                vec3 n=Y;
                float bevelLight=0.;
                if(shape==0) {
                    vec3 id=1./mix(d,vec3(.0000001),lessThan(abs(d),vec3(.0000001)));
                    vec3 l=-q*id-h*abs(id), u=-q*id+h*abs(id);
                    float e=max(l.x,max(l.y,l.z));
                    if(e<=.001 || e>=min(hit,min(u.x,min(u.y,u.z)))) continue;
                    hit=e;
                    vec3 w=q+hit*d;
                    float rb=min(bevel,.86*min(h.x,min(h.y,h.z)));
                    vec3 bend=sign(w)*max(vec3(0.),abs(w)-h+rb);
                    n=normalize(bend);
                    bevelLight=1.-max(abs(n.x),max(abs(n.y),abs(n.z)));
                } else if(shape==1) {
                    float dd=max(dot(d.xy,d.xy),1.e-14);
                    float closest=-dot(q.xy,d.xy)/dd;
                    vec2 cp=q.xy+d.xy*closest;
                    float r2=dot(cp,cp);
                    if(r2>h.x*h.x && dd>.0000001) continue;
                    float h1=(sign(-d.z)*h.z-q.z)/(abs(d.z)>.0000001?d.z:.0000001);
                    vec2 cut=q.xy+h1*d.xy;
                    float rr=dot(cut,cut);
                    if(h1>.001 && h1<hit && rr<=h.x*h.x && rr>=h.y*h.y) hit=h1;
                    if(dd>1.e-12) {
                        float h2=closest-sqrt(max(0.,(h.x*h.x-r2)/dd));
                        if(h2>.001 && h2<hit && abs(q.z+h2*d.z)<h.z) hit=h2;
                        if(h.y>0. && r2<h.y*h.y) {
                            float h3=closest+sqrt((h.y*h.y-r2)/dd);
                            if(h3>.001 && h3<hit && abs(q.z+h3*d.z)<h.z) hit=h3;
                        }
                    }
                    if(hit>=limit) continue;
                    vec3 w=q+hit*d;
                    float R=length(w.xy);
                    float rb=min(bevel,min((h.x-h.y)*.41,h.z*.68));
                    float outB=max(0.,R-h.x+rb);
                    float inB=h.y>0.?max(0.,h.y+rb-R):0.;
                    n=normalize(vec3(w.xy*((outB-inB)/max(R,1.e-7)),sign(w.z)*max(0.,abs(w.z)-h.z+rb)));
                    bevelLight=abs(n.z)*(1.-abs(n.z));
                } else {
                    vec3 dr=d/h, pr=q/h;
                    float dd=dot(dr,dr), closest=-dot(dr,pr)/dd;
                    vec3 cp=pr+closest*dr;
                    float disc=1.-dot(cp,cp);
                    if(disc<0.) continue;
                    hit=closest-sqrt(disc/dd);
                    if(hit<=.001 || hit>=limit) continue;
                    n=normalize((pr+hit*dr)/h);
                }
                if(shadow) {key=.13; break;}
                depth=hit; limit=hit; surface=m; local=q+d*hit; dim=h; N=basis*n; edge=bevelLight;
                side=s;
            }
        }

    }
    vec3 p=eye+depth*ray, world=p+X*travel;
    float pixelSize=depth*aperture/864.;
    vec3 result=vec3(0.);
    if(surface!=0) {
        // Five scales of value noise, attached to the moving part, the
        // locomotive or the ground. Filter fine relief in the long shots.
        vec3 uvw=local;
        if(surface==stone || surface==vault || surface==deck || surface==planks || surface==rail || surface==snow)
            uvw=world;
        if(surface==enamel || surface==chimney || surface==door) uvw=p;
        vec2 uv=uvw.xy+uvw.z*vec2(.37,.93);
        if(surface==coal) uv=vec2(uvw.x,uvw.y-uvw.z)*2.17;
        float f=0., fine=0., grit=0.;
        vec2 texel=uv*vec2(2.3,1.97);
        for(int j=0;j<6;j++) {
            vec2 u=fract(texel); u=u*u*(3.-2.*u);
            uvec2 id=uvec2(ivec2(floor(texel)));
            uvec4 g=(id.x+uvec4(0,1,0,1))*0xb5297a4du+(id.y+uvec4(0,0,1,1))*0x68e31da4u;
            g=(g^(g>>16u))*0x7feb352du;
            g=(g^(g>>15u))*0x846ca68bu;
            vec4 a=vec4(g^(g>>16u))*(1./4294967296.);
            float l=mix(mix(a.x,a.y,u.x),mix(a.z,a.w,u.x),u.y)-.5;
            if(j<3) f+=l*exp2(-.68*float(j));
            else fine+=l*(1.-smoothstep(.45,1.7,pixelSize*exp2(1.3*float(j))));
            if(j==5) grit=l;
            texel=mat2(1.83,1.62,-1.62,1.83)*texel+7.17;
        }
        float polishing=0., lacquer=0., cold=0., weather=.91+.17*f+.073*fine;
        vec3 base=vec3(.075,.091,.115);
        vec3 glint=vec3(.68,.816,1.);
        vec3 emission=vec3(0.);
        float occ=1.;
        float polar=atan(local.y,local.x+.00000001);
        float R=length(local.xy);
        float incidence=clamp(dot(N,-ray),0.,1.);
        float fres=pow(1.-incidence,3.);
        if(surface==red || surface==pilot) {
            base=vec3(.268,.092,.067);
            if(surface==red) base*=vec3(.77,.86,.98);
            lacquer=.45;
            float scar=smoothstep(.37,.68,f+.38*fine);
            base=mix(base,vec3(.157,.152,.156),scar);
            if(surface==pilot) {
                vec2 u=vec2(mod(p.z+.054,.108)-.054,p.y-1.39-sprung);
                if(length(u)<.024) {
                    base*=.4; polishing=.52; N=normalize(N+vec3(0,u.y,u.x)*48.);
                }
            } else if(dim.x>.49 && R>.583) {
                float angle=mod(polar+pi/16.,pi/8.)-pi/16.;
                float bolt=length(vec2(angle*.684,R-.687));
                if(bolt<.016) {
                    N=normalize(N+vec3(cos(polar),sin(polar),0.)*(R-.687)*53.);
                    polishing=.4;
                }
                occ*=.6+.4*smoothstep(.66,.701,R);
                base*=1.-.33*exp(-abs(R-.718)*532.);
            }
        } else if(surface==enamel || surface==iron || surface==chimney || surface==door || surface==rivets) {
            lacquer=.59;
            if(surface==enamel) {
                base=vec3(.06,.117,.13);
                lacquer=.86;
                float x=mod(p.x+4.57+.5365,1.073)-.5365;
                float a=atan(p.y-2.656-sprung,p.z+.000001);
                vec2 u=vec2(abs(x)-.064,mod(a+.056,.112)-.056);
                occ*=.53+.47*smoothstep(.037,.17+.07*f,abs(x));
                float d=length(u);
                if(d<.015) {
                    base*=.53; polishing=.38;
                    N=normalize(N+vec3(u.x*sign(x),u.y*cos(a),-u.y*sin(a))*61.);
                }
                float g=mod(p.x+.49,.74)-.37;
                float joint=length(vec2(g,p.y-2.871-sprung));
                occ*=.71+.29*smoothstep(.033,.098,joint);
                if(joint<.038) polishing=.62;
                if(abs(a+.092)<.024) base*=.71;
            }
            if(surface==chimney) {
                base*=.6+.33*smoothstep(3.71,4.33,p.y);
                occ*=smoothstep(.227,.292,R);
            }
            if(surface==door) {
                float a=mod(polar+pi/44.,tau/44.)-pi/44.;
                vec2 b=vec2(R-.929,a*.929);
                float k=length(b);
                if(k<.032) {
                    base*=.67; polishing=.72;
                    N=normalize(N+vec3(0.,b.x*cos(polar)-b.y*sin(polar),b.x*sin(polar)+b.y*cos(polar))*34.);
                }
                occ*=.5+.5*smoothstep(0.,.109,abs(R-.817));
                float latch=mod(polar+pi*.1,pi*.2)-pi*.1;
                if(abs(latch)<.048 && abs(R-.786)<.084) {
                    base*=.54; polishing=.3+.43*smoothstep(.034,.047,abs(latch));
                }
                if(R<.78 && p.z>0. && p.z<.817)
                    occ*=.61+.39*smoothstep(.019,.136,abs(abs(p.y-2.65)-.389));
            }
            if(surface==rivets) {
                vec2 b=vec2(mod(p.x+.064,.173)-.0865,local.y);
                if(dim.x<.3) b=vec2(mod(p.z+.092,.185)-.0925,local.y);
                if(length(b)<.021) {polishing=.77; N=normalize(N+vec3(b,0.)*57.);}
                if(abs(local.y)>.055) polishing=.51;
                if(dim.z>.4 && dim.x<.3 && dim.y<.003) {
                    float l=mod(local.z+.03,.06)-.03;
                    polishing=.217+.563*smoothstep(.009,.015,abs(l));
                    base*=.62+.45*smoothstep(.009,.013,abs(l));
                    N=normalize(N+Y*sign(l)*.62*exp(-abs(abs(l)-.013)*142.));
                }
                if(p.y>1.797 && p.y<1.837 && p.x<3.6 && dim.x>4.) cold=.84*smoothstep(.11,.316,f+.106*fine+.173*(p.y-1.81)*33.);
            }
            if(surface==iron && p.x>4.21 && abs(abs(p.z)-.879)<.32 && p.y<1.71) {
                lacquer=.08;
                float wear=(1.-smoothstep(.105,.219,R+.038*fine));
                polishing=.26+.31*wear;
                base+=.032*wear;
            }
        } else if(surface==steel || surface==tyre || surface==rail || surface==chrome || surface==rod || surface==pin || surface==hub) {
            base=vec3(.165,.172,.19);
            polishing=.66;
            if(surface==tyre) {
                float q=R/dim.x;
                base*=.84;
                polishing=.51+.28*step(.979,q);
                if(q<.83) {base*=.42; polishing=.28;}
                if(q<.31) {base*=1.8; polishing=.67;}
                float seam=min(abs(q-.956),abs(q-.914));
                occ*=.34+.66*smoothstep(.003,.011,seam);
                float cut=sin(1520.*R+2.*f);
                weather+=.037*cut;
                if(abs(N.z)<.7) polishing=.94;
            }
            if(surface==rail) {
                polishing=N.y>.14?.91:.38;
                occ*=.59+.41*smoothstep(.002,.017,abs(mod(world.x-11.289+8.7,17.4)-8.7));
                float x=mod(p.x+.895,1.79)-.895;
                if(p.x<.87 && p.x>-4.45) occ*=.37+.63*smoothstep(.035,.64,abs(x));
            }
            if(surface==chrome) polishing=.93;
            if(surface==rod) {
                float v=abs(local.y)/dim.y;
                float k=abs(local.x)/dim.x;
                float blend=smoothstep(.41,.56,v);
                float groove=(1.-blend)*(1.-smoothstep(.831,.901,k));
                base*=1.-.44*groove;
                polishing=.77-.48*groove;
                N=normalize(N-Y*sign(local.y)*exp(-abs(v-.484)*18.)*.42);
                occ*=.46+.54*smoothstep(.125,.254,dim.x-abs(local.x));
                weather+=.034*sin(local.y*1751.+2.2*f+.7*sin(local.x*13.));
            }
            if(surface==hub || surface==pin) {
                float u=R/dim.x;
                float g=mod(polar+pi/5.,tau/5.)-pi/5.;
                if(surface==hub && dim.x>.1) {
                    vec2 sh=vec2(u-.722,g*.68);
                    occ*=.52+.48*smoothstep(.095,.209,length(sh));
                    if(length(sh)<.1) {
                        N=normalize(N+vec3(sh.x*cos(polar)-sh.y*sin(polar),sh.x*sin(polar)+sh.y*cos(polar),0)*11.);
                        polishing=.89; base*=1.15;
                    }
                    occ*=.48+.52*smoothstep(.012,.039,abs(u-.855));
                } else {
                    float h=mod(polar+pi/6.,pi/3.)-pi/6.;
                    float k=u*cos(h);
                    base*=.65+.1*fine;
                    if(k<.69) {
                        base*=1.77; polishing=.86;
                        N=normalize(N+vec3(cos(polar-h),sin(polar-h),0.)*smoothstep(.535,.7,k)*1.61);
                    }
                    occ*=.42+.58*smoothstep(.021,.084,abs(k-.711));
                    occ*=.24+.76*smoothstep(.125,.216,u);
                }
                weather+=.035*sin(1441.*R+f*3.);
            }
        } else if(surface==brass || surface==bronze) {
            base=vec3(.37,.224,.115)*(surface==bronze?.68:.94);
            glint=vec3(1.,.784,.492); polishing=.74;
            occ*=.64+.36*smoothstep(.0,.022,abs(R-dim.y));
        } else if(surface==lampGlass || surface==port) {
            float rho=R/max(.001,dim.x);
            float beam=pow(max(0.,-ray.x),6.);
            float focal=length(local.xy/dim.x+vec2(ray.y,ray.z)*.23);
            float ring=exp(-abs(rho-.755)*20.);
            float lens=clamp(1.-rho*rho,0.,1.);
            float grooves=.91+.09*sin(99.*local.y+41.*local.x);
            float core=(.221+.54*beam)*lens+.22*ring+1.95*exp(-focal*focal*19.);
            if(surface==port) core*=.54;
            base=vec3(.124,.083,.051);
            emission=vec3(1.,.58,.196)*core*grooves+vec3(.36,.47,.53)*max(0.,core-.815);
            polishing=.56;
        } else if(surface==roof || surface==snow || surface==deck) {
            base=vec3(.458,.554,.674);
            if(surface==roof && N.y<.2) base*=.21+.73*smoothstep(.043,.225,f+.086*fine+.284*(local.y/.08));
            if(surface==snow) occ*=.58+.42*smoothstep(1.12,2.25,abs(p.z));
            weather+=.016*fine+.013*grit;
        } else if(surface==coal) {
            base=vec3(.06,.069,.084);
            weather+=.381*fine+.188*grit;
            cold=.47*smoothstep(.221,.54,f+.087*fine)*smoothstep(.05,.64,N.y);
        } else if(surface==planks) {
            base=vec3(.134,.118,.123);
            float dx=abs(mod(world.x+.3175,.635)-.3175);
            if(dx>.137) base*=.58+.38*fine;
            if(abs(p.z)>.844 && f+.18*fine>-.094) cold=.68;
        } else if(surface==coach || surface==cab || surface==tender) {
            // The backing wall, light shade, upholstery, rack, hanging fabric
            // and glass occupy different depths along the incoming ray.
            bool saloon=surface==coach;
            float pitch=saloon?1.318:1.052;
            vec2 w=saloon?vec2(local.x,local.y-.39):vec2(local.x-.263,local.y-.371);
            if(!saloon) w.x-=pitch*.5;
            float ix=floor(w.x/pitch+.5);
            w.x-=ix*pitch;
            vec2 size=saloon?vec2(.509,.486):vec2(.377,.401);
            vec2 d=abs(w)-size;
            float radius=length(max(d+.068,0.))+min(max(d.x,d.y)+.068,0.)-.068;
            bool bay=surface!=tender && (saloon?abs(ix)<5.5:abs(ix+.5)<.6);
            float flange=min(abs(abs(local.y)-.979),abs(local.y+.603));
            if(surface==tender) flange=abs(abs(local.y)-.674);
            base=saloon?vec3(.219,.072,.051):vec3(.047,.113,.119);
            lacquer=.86;
            float rib=abs(w.x)-.5*pitch;
            if(surface==tender) rib=abs(mod(local.x+.4375,.875)-.4375);
            if(abs(rib)<.036) {
                base*=.63;
                polishing=.21;
                vec2 stud=vec2(rib,mod(local.y+.085,.17)-.085);
                if(length(stud)<.021) {polishing=.68; N=normalize(N+vec3(stud,0)*47.);}
            }
            if(surface==tender && local.x< -2.4) {
                float x=abs(local.x+2.827);
                float rung=mod(local.y+.112,.224)-.112;
                if(abs(x-.226)<.032 || (x<.226 && abs(rung)<.019)) {
                    base*=.51;
                    polishing=.47;
                    N=normalize(N+vec3((x-.226)*29.,rung*63.,0.)*(x<.191?vec3(0.,1.,0.):vec3(1.,0.,0.)));
                }
            }
            if(flange<.016 || (bay && abs(radius-.047)<.017)) {
                base=vec3(.351,.201,.083); glint=vec3(.91,.69,.38); polishing=.537;
            }
            if(bay && radius>0. && radius<.04) {
                base=vec3(.118,.073,.049);
                N=normalize(N+vec3(sign(w)*smoothstep(vec2(-.045),vec2(.01),d),0.)*.68);
            }
            if(bay && radius<=0. && N.z>.5) {
                float seed=ix+floor((p.x-local.x+3.)/17.64)*19.+73.;
                vec3 hash=fract(vec3(seed)*vec3(.1031,.11369,.13787));
                hash+=dot(hash,hash.yzx+33.33);
                vec3 rnd=fract((hash.xxy+hash.yxx)*hash.zyx);
                float lampPower=saloon?.139+.961*smoothstep(.097,.582,rnd.x):.67;
                vec2 slope=ray.xy/max(.035,-ray.z);
                vec2 wall=w+slope*1.89;
                wall.x=mod(wall.x+.5*pitch,pitch)-.5*pitch;
                vec2 seat=w+slope*.542;
                seat.x=mod(seat.x+.5*pitch,pitch)-.5*pitch;
                vec2 light=w+slope*(.5+.4*rnd.z)-vec2((rnd.x-.5)*.17,.014+.133*rnd.y);
                light.x=mod(light.x+.5*pitch,pitch)-.5*pitch;
                vec3 room=vec3(.49,.24,.083)*(.78+.3*cos(4.*wall.x));
                if(abs(wall.x)>.484 || abs(wall.y)>.377) room*=.38;
                if(wall.y>.42) room=vec3(.133,.08,.051);
                float halo=exp(-3.74*length(light));
                room+=vec3(.781,.44,.18)*halo;
                if(abs(seat.x)>.45 && seat.y<-.088-.117*pow(6.*(abs(seat.x)-.556),2.))
                    room=vec3(.142,.058,.032)*(.76+.44*abs(sin(seat.x*57.)));
                if(abs(light.x)<.011 && light.y>0.) room*=.17;
                if(abs(light.y-.263)<.012 || abs(light.y-.288)<.009) room*=.23;
                if(rnd.y>.6 && light.y>.271 && abs(light.x-.17)<.234) room*=.16;
                if(saloon && rnd.z<.78 && abs(light.y)<.074 && abs(light.x)<.119-.45*light.y)
                    room=vec3(1.64,1.01,.423)*(.93+.07*cos(132.*light.x));
                if(saloon && abs(light.x)<.051 && abs(light.y+.083)<.029) room=vec3(2.21,1.69,.824);
                if(!saloon) {
                    vec2 gauge = w + .687*slope+vec2(.512,-.091)*ix;
                    room*=vec3(.91,.878,.74)*(ix<-.1?.63:1.);
                    if(abs(gauge.x-.14)<.032 || abs(gauge.x+.276)<.021) room*=.142;
                    float r=length(gauge-vec2(.131,-.137));
                    if(r<.121 && ix>-.1) {
                        room=r<.094?vec3(.66,.49,.313):vec3(.16,.088,.043);
                        vec2 dial=gauge-vec2(.131,-.137);
                        if(abs(dial.x+.62*dial.y)<.007 && dial.y>.0 && dial.y<.072) room*=.11;
                    }
                    if(abs(gauge.y+.254)<.041) room*=.113;
                }
                float fold=w.x+.027*slope.x+.022*sin(w.y*6.+rnd.x*41.);
                float curtain=(rnd.y>.77?.17:.392)+.11*rnd.z-.118*abs(w.y+.233);
                if(rnd.x<.129) curtain=-.05;
                if(fold>curtain || fold<-.426+.124*rnd.y) {
                    room=vec3(.38,.177,.092)*(.767+.267*sin(fold*58.+sin(27.*fold))+.12*cos(fold*87.));
                }
                vec3 reflection=reflect(ray,N);
                float tree=reflection.x+.0047*travel+.0014*fine;
                float woods=smoothstep(-.071,.131,reflection.y-.066-.083*sin(19.*tree)-.026*sin(147.*tree));
                float sheen=.092+.263*woods+.336*fres;
                float fog=exp(-abs(radius)*17.)*(.64+.28*fine);
                float run=.046*pow(abs(sin(91.*local.x+5.4*f)),12.);
                emission=room*lampPower*(1.-.437*fres-.64*fog)+vec3(.29,.434,.562)*(sheen+run+fog*.396);
                base*=.071; lacquer=.09;
                if(abs(w.y-size.y*.621)<.023) {emission*=.106; base=vec3(.17,.093,.05);}
            }
        } else if(surface==stone || surface==vault) {
            // Stagger the masonry courses. The radial stones of each arch
            // turn through equal angles rather than following the courses.
            vec2 v=vec2(mod(world.x,28.)-14.,world.y+16.17);
            float ar=length(v);
            bool radial=v.y>=-.073 && ar<13.29;
            vec2 block=vec2(world.x+.41*world.z,world.y);
            if(radial) block=vec2(atan(v.y,v.x+.00001)*12.44,ar-11.68);
            float height=radial?(ar>12.86?.433:1.18):.449;
            if(radial && ar>12.86) block.y-=1.18;
            float row=floor(block.y/height);
            float width=radial?.7516:1.041+.221*sin(73.7*row);
            vec2 b=vec2(block.x+(radial?0.:437.13*sin(row*43.17)),block.y);
            vec2 cell=floor(b/vec2(width,height));
            vec2 u=mod(b,vec2(width,height))-.5*vec2(width,height);
            float grain=fract(sin(dot(cell,vec2(21.52,193.13)))*1564.75);
            float joint=min(width*.5-abs(u.x),height*.5-abs(u.y))+.023*fine;
            float relief=1.-smoothstep(.014,.046+pixelSize*.45,joint);
            base=vec3(.178,.215,.263)*(.72+.421*grain+.173*f+.119*fine);
            if(radial) base*=1.18;
            if(ar>13.16 && ar<13.84 && v.y>0.) base*=.7+.3*smoothstep(13.29,13.84,ar);
            if(abs(ar-13.316)<.084+.057*fine && v.y>7.1) cold=.94;
            occ=.57+.43*smoothstep(.9,3.,-world.y);
            occ*=.718+.282*smoothstep(11.56,13.33,ar);
            base*=1.-.47*relief;
            base+=.081*relief*step(u.y,0.);
            base*=.84+.17*sin(world.x*.063+world.y*.027)+.103*cos(world.x*.141+2.);
            if(surface==vault) {base*=.4+.49*pow(min(1.,abs(p.z)/2.72),3.); occ*=.72;}
            if(world.y>-.82 && world.y<-.69) base*=.51;
            if(world.y>-.34) cold=.77;
        }

        // Cool sky and snow fill, warm low key, broad reflected horizon,
        // then the small moving streaks visible only on worn bearing faces.
        if(p.y<1.68 && p.y>-.2 && surface!=snow) {
            float occlusion=smoothstep(.613,1.338,abs(p.z));
            occ*=mix(.457,1.043,occlusion);
            if(surface==red || surface==tyre) {
                float rodY=.82+.318*sin(crank+(side<0.?pi*.5:0.));
                occ*=.51+.49*smoothstep(.04,.21,abs(p.y-rodY));
            }
            occ*=.587+.413*smoothstep(.003,.118,p.y);
        }
        float top=clamp(N.y*.5+.5,0.,1.);
        float direct=max(0.,dot(N,sun))*key;
        vec3 light=mix(vec3(.54,.592,.69),vec3(.867,1.,1.17),top)+vec3(.716,.516,.339)*direct;
        vec3 refl=reflect(ray,normalize(N+.019*vec3(fine,f,grit)));
        float horizon=exp(-abs(refl.y-.109-.08*sin(4.*refl.x+uv.x*.671))*11.);
        float stripe=exp(-abs(refl.y+.096+.024*f+.064*sin(3.*uv.x))*39.);
        float cloud=smoothstep(-.186,.58,refl.y)*(.59+.23*f+.18*sin(8.*refl.x));
        float spec=pow(max(0.,dot(refl,sun)),28.)*key;
        float echo=pow(max(0.,dot(refl,normalize(vec3(-.48,.47,.73)))),21.);
        float window=exp(-pow(abs((p.x+.661*travel+107.)*.661),2.))*(t<4.75?1.:0.);
        float soft=.057+.151*cloud+.119*horizon+.071*stripe+.159*edge+.186*fres;
        float shine=.083+.221*cloud+.216*horizon+.164*stripe+.378*edge+.231*fres;
        vec3 specular=glint*(polishing*shine+lacquer*soft+.048*fres);
        specular+=vec3(1.,.72,.408)*((polishing+.37*lacquer)*(.67*spec+window*(.098+.24*horizon)));
        specular+=vec3(.416,.65,1.)*echo*(.36*polishing+.148*lacquer);
        base=mix(base,vec3(.481,.588,.724),cold);
        if(t<4.75 && p.y<1.78) {
            vec3 steelSky=vec3(.533,.689,.914);
            float band=exp(-abs(refl.y+.21-.131*refl.x-.34*sin(p.x*1.56+t*.417))*5.3);
            float pinLight=exp(-abs(p.x+.26*travel+43.5)*2.7);
            specular+=steelSky*(.043+.173*band+.183*polishing*band+.068*polishing);
            specular+=vec3(.28,.147,.065)*pinLight*polishing;
            light*=1.419;
            occ=mix(occ,1.,.152);
        }
        result=occ*weather*(base*light+specular*(.74+.318*weather))+emission;
        float mist=1.-exp(-.00206*depth);
        mist+=.227*smoothstep(19.,69.,-p.y);
        result=mix(result,vec3(.332,.458,.599),clamp(mist,0.,.781));
    }
    if(surface==0) {
        // Blue hour. A thin broken cloud layer passes over the moon.
        float elevation=ray.y;
        float azimuth=atan(ray.x,-ray.z+.0000001);
        vec2 q=vec2(azimuth*.62-t*.001,elevation*3.12)*4.6;
        float cirrus=0.;
        for(int j=0;j<6;j++) {
            vec2 id=floor(q), u=fract(q); u=u*u*(3.-2.*u);
            vec4 h=fract((id.x+vec4(0,1,0,1))*.1031+(id.y+vec4(0,0,1,1))*.38167);
            h=fract(h*(h+33.33)*(2.*h+.001));
            cirrus+=(mix(mix(h.x,h.y,u.x),mix(h.z,h.w,u.x),u.y)-.5)*exp2(-.59*float(j));
            q=mat2(1.969,.314,-.314,1.969)*q+3.1;
        }
        vec3 horizon=vec3(.813,.613,.546);
        vec3 sky=mix(horizon,vec3(.286,.451,.668),smoothstep(.013,.278,elevation+.113*cirrus));
        sky=mix(sky,vec3(.084,.153,.277),smoothstep(.167,.677,elevation));
        sky+=vec3(.122,.108,.11)*cirrus;
        vec3 moonDir=normalize(vec3(.696,.144,-.727));
        float moonR=length(ray-moonDir)/.0159;
        vec2 moonUV=vec2(dot(ray,normalize(cross(moonDir,Y))),ray.y-moonDir.y)/.0159;
        float sea=.416*sin(moonUV.x*12.+sin(moonUV.y*7.))+cos(moonUV.y*5.+sin(moonUV.x*7.));
        sea+=.317*cos(moonUV.x*19.+moonUV.y*12.1+sin(moonUV.y*18.));
        float veil=1.-smoothstep(.073,.651,cirrus)*.74;
        sky+=vec3(.173,.182,.183)*exp(-moonR*.481);
        sky=mix(sky,vec3(.952,.955,.961)-.062*sea-.137*max(0.,-moonUV.x),
                (1.-smoothstep(.921,1.05,moonR))*veil);
        result=sky;

        // Intersect the view with a sequence of folded mountain ridges
        // and sloping bands of forest fixed in the valley, far to near.
        vec3 into=normalize(t<4.75?vec3(.28,0,-1):
                            t<9.5?vec3(-.62,0,-1):
                            t<14.5?vec3(-.86,0,-1):
                            t<18.25?vec3(-.47,0,-1.):
                            t<22.75?vec3(-1,0,-.29):vec3(.59,0,-1.));
        if(t<4.75) into=vec3(0,0,-1);
        vec3 across=cross(into,Y);
        float d=max(.021,dot(ray,into));
        for(int band=0;band<9;band++) {
            float b=float(band);
            bool rock=band<3;
            float range=rock?3541.-b*1149.:641.-(b-3.)*111.;
            float plane=(range-dot(origin,into))/d;
            if(plane<.1) continue;
            vec3 ground=origin+plane*ray;
            float x=dot(ground,across);
            float y=ground.y;
            float scale=rock?range:range+196.;
            float v=x/scale;
            float seed=b*93.312;
            float ridge=0., fall=0., grit=0.;
            float u=v*(rock?3.71:2.66)+seed;
            float amplitude=1.;
            for(int k=0;k<10;k++) {

                float sampleU=u;
                float i=floor(sampleU), s=fract(sampleU);
                uvec2 g=uvec2(ivec2(int(i),int(i)+1))*0x9e3779b9u;
                g=(g^(g>>16u))*0x7feb352du;
                g=(g^(g>>15u))*0x846ca68bu;
                vec2 h=vec2(g^(g>>16u))*(1./4294967296.);
                float eased=mix(s,s*s*(3.-2.*s),rock?.227:.823);
                float L=mix(h.x,h.y,eased)-.5;
                ridge+=L*amplitude*(rock || k<5 ? 1.:0.);
                float shift=(y/scale)*(.27+.22*sin(v*17.+seed))*(rock?3.71:2.66)*exp2(float(k));
                float f=fract(u+shift);
                float l=sin(f*3.14159)*(h.y-h.x);

                fall+=l*amplitude;
                if(k>2) grit+=l*.357;
                u=2.013*u+7.9; amplitude*=rock?.556:.483;
            }
            float crest=rock?(.127-.036*b+.184*ridge)*scale:(-.003-.017*(b-3.)+.083*ridge)*scale;
            if(rock) {
                crest+=scale*.029*cos(v*13.+b*2.47);
                float h=crest-y;
                if(h<0.) continue;
                float cold=smoothstep(.02,.165,y/scale);
                // Fold snow fields around diagonal gullies. A second
                // spatial axis gives the rock a face below the skyline.
                vec2 uv=vec2(v,y/scale);
                float relief=0., rockFace=0., talus=0.;
                vec2 at=vec2(uv.x*12.4,uv.y*8.1)+seed;
                float freq=1.;
                for(int octave=0;octave<7;octave++) {
                    vec2 u=fract(at); u=mix(u,u*u*(3.-2.*u),.431);
                    uvec2 c=uvec2(ivec2(floor(at)));
                    uvec4 g=(c.x+uvec4(0,1,0,1))*0x9e3779b9u+(c.y+uvec4(0,0,1,1))*0x85ebca6bu;
                    g=(g^(g>>16u))*0x7feb352du;
                    g=(g^(g>>15u))*0x846ca68bu;
                    vec4 r=vec4(g)*(1./4294967296.);
                    vec2 f=mix(r.xz,r.yw,u.x);
                    float z=mix(f.x,f.y,u.y)-.5;
                    relief+=freq*abs(z);
                    rockFace+=freq*mix(r.y-r.x,r.w-r.z,u.y)*sign(z);
                    talus+=(f.y-f.x)*freq;
                    at=mat2(1.89,.722,-.722,1.89)*at+vec2(z,abs(z))*1.41+vec2(2.67,3.14);
                    freq*=.737;
                }
                float crag=clamp(.57-.376*rockFace+.27*talus+.23*relief-.084*abs(talus),0.,1.);
                float ice=smoothstep(.416,.86,crag+.211*cold-.122*relief);
                vec3 alps=mix(vec3(.167,.238,.323),vec3(.511,.617,.759),ice);
                alps+=vec3(.371,.233,.146)*max(0.,crag-.563)*cold;
                alps*=.836+.176*crag+.103*talus-.112*rockFace;
                vec3 veilColor=mix(vec3(.539,.63,.762),horizon,smoothstep(.061,.288,elevation)*.44);
                float haze=clamp(.658-.106*b+.346*smoothstep(.0,.13,h/scale),.0,.91);
                result=mix(alps,veilColor,haze);
            } else {
                // The nearest slope drops away under the centre spans.
                if(t>=22.75) crest+=mix(-52.,28.,smoothstep(92.,283.,abs(ground.x)))*smoothstep(4.,8.,b);
                if(t>=9.5 && t<14.5) crest-=54.*smoothstep(4.,8.,b);
                if(t>=18.25 && t<22.75) crest+=32.;
                if(t>=4.75 && t<9.5) crest+=22.*smoothstep(5.,8.,b);
                float crown=crest-y;
                if(crown< -27.) continue;
                float tree=0., snowLoad=0., shade=.27;
                float treeRow=max(0.,floor(crown/7.133)-1.);
                for(int row=0;row<4;row++) {
                    float rowID=treeRow+float(row);
                    float pitch=4.4-.44*sin(rowID*17.8);
                    float qx=x/pitch+seed+2.312*rowID;
                    float fi=floor(qx), dx=fract(qx)-.5;
                    vec3 rnd=fract(vec3(fi+seed+73.*rowID)*vec3(.1031,.103,.0973));
                    rnd+=dot(rnd,rnd.yzx+33.33);
                    rnd=fract((rnd.xxy+rnd.yxx)*rnd.zyx);
                    float height=5.5+10.8*rnd.x;
                    float dy=(crown+height-rowID*7.133)/height;
                    if(dy<0. || dy>1.24) continue;
                    float lean=dx+(rnd.y-.5)*.242+(rnd.z-.5)*.178*dy;
                    float tier=dy*(10.+rnd.y*13.)+.54*sin(lean*13.+rnd.x*6.);
                    float beard=.618+.187*fract(tier)+.114*sin(tier*3.471)+.147*sin(77.*lean+rnd.y*34.);
                    beard+=.127*sin(131.*dy+lean*11.+rnd.x*3.41)+.079*cos(dy*271.-lean*132.);
                    float width=(.447+.27*rnd.z)*pow(dy,.769)*beard*(1.-smoothstep(.91,1.24,dy));
                    if(abs(lean)<width+.008) {
                        tree=1.;
                        snowLoad=clamp(.263-.17*fract(tier)+.073*sin(lean*41.+tier*5.)+.113*grit+.032*sin(dy*91.),0.,1.);
                        shade=.142+.36*rnd.y+.103*lean;
                    }
                }
                if(tree<.5 && crown<0.) continue;
                vec3 canopy=vec3(.07,.134,.216)*(.91+.24*fall+.28*grit);
                if(tree>.5) canopy=vec3(.067,.134,.223)*(.624+shade)+snowLoad*vec3(.217,.258,.314);
                canopy+=vec3(.078,.089,.119)*smoothstep(17.,78.,crown);
                float whorl=.62*sin(x*.029+t*.142)+.44*sin(x*.044-y*.071-t*.086);
                float fog=clamp(.778-.112*(b-3.)+.091*whorl+.197*smoothstep(3.,56.,crown),.046,.939);
                fog+=.16*exp(-abs(y*.071+.63*whorl-.113));
                result=mix(canopy,vec3(.387,.506,.662),min(fog,1.));
            }
        }
        result+=vec3(.109,.125,.148)*smoothstep(.016,.341,-elevation);
    }
    // Exhaust is a time-parametric participating medium. The coordinates
    // k = height - longitudinal displacement, transverse distance and width
    // follow a jet that first lifts, then bends back into the relative wind.
    // Integrate transmittance from the eye to the first solid surface.
    vec3 source=eye-stack;
    vec3 aMin=(vec3(-111.,-.046,-13.)-source)*inv;
    vec3 aMax=(vec3(.863,44.,13.)-source)*inv;
    vec3 vmin=min(aMin,aMax), vmax=max(aMin,aMax);
    float start=max(max(vmin.x,vmin.y),max(0.,vmin.z));
    float end=min(min(vmax.x,vmax.y),min(depth,vmax.z));
    if(start<end) {
        float h=start;
        float transmittance=1.;
        vec3 scattered=vec3(0.);
        for(int j=0;j<150;j++) {
            if(h>=end || transmittance<.009) break;
            vec3 q=source+h*ray;
            float k=max(-.42,q.y-q.x);
            float positive=max(0.,k);
            float decay=exp(-.571*positive);
            float lift=min(k,0.)+.227*positive+1.274*(1.-decay)+.643*(1.-exp(-.079*positive));
            float dy=.227+.727*decay+.051*exp(-.079*positive);
            float advected=k-12.87*t;
            float emissionTime=t-k/12.87;
            float beat=.5+.5*cos(4.*(.931-emissionTime*(9.633/.82)));
            float wake=1.-exp(-.278*positive);
            float gust=.131*sin(.731*advected+.49*t)+.249*sin(.31*advected+.23*t)+.512*cos(.14*advected);
            float width=.221+.102*positive+.761*(1.-exp(-.369*positive));

            float pulse=(beat-.5)*exp(-.38*k);
            width*=1.+.24*pulse+.052*wake*sin(advected*.532);
            vec2 yz=vec2((q.y-lift)/length(vec2(dy,1.-dy)), q.z);
            yz-=width*wake*vec2(.462*gust,.151*sin(.417*advected+.47*t)+.257*sin(advected*.173));
            yz.x+=max(0.,q.x-q.y-.42);
            float dist=length(yz);
            float delta=dist-width*1.49;
            if(delta>0.) {
                h+=max(.031+.134*width,delta*.362);
                continue;
            }
            float stepSize=max(.024,.117*width);
            float dt=min(stepSize,end-h);
            h+=stepSize;
            // Advected three-dimensional lattice noise. Adjacent scales
            // exchange weight as the exhaust rolls up and expands. Their
            // wavelengths are fixed so growth cannot stretch the time axis.
            vec3 moving=vec3(advected,yz);
            vec3 w=moving*vec3(.119,.184,.184)+vec3(.0,t*.146,-t*.084);
            float f=0., curl=0., lightNoise=0.;
            float octave=clamp(3.49-log2(width),1.15,5.36);
            for(int level=0;level<8;level++) {
                vec3 a=fract(w); a=a*a*(3.-2.*a);
                uvec3 cell=uvec3(ivec3(floor(w)));
                uvec4 id=(cell.x+uvec4(0,1,0,1))*0x9e3779b9u+
                         (cell.y+uvec4(0,0,1,1))*0x85ebca6bu+cell.z*0xc2b2ae35u;
                uvec4 off=id+0xc2b2ae35u;
                id=(id^(id>>16u))*0x7feb352du;
                off=(off^(off>>16u))*0x7feb352du;
                id=(id^(id>>15u))*0x846ca68bu;
                off=(off^(off>>15u))*0x846ca68bu;
                vec4 g=mix(vec4(id),vec4(off),a.z)*(1./4294967296.);
                float m=mix(mix(g.x,g.y,a.x),mix(g.z,g.w,a.x),a.y)-.5;
                float power=exp2(-.976*abs(float(level)-octave));
                f+=m*power;
                lightNoise+=(mix(g.z,g.w,a.x)-mix(g.x,g.y,a.x))*power;
                curl+=m*power*(level%2==0?-1.:1.);
                w=vec3(1.661*w.x+.996*w.y,-.997*w.x+1.661*w.y,1.936*w.z)+
                        vec3(3.28,6.18,-9.74)+m*vec3(.75,.67,-.84);
                w.yz=vec2(.82*w.y+.572*w.z,-.572*w.y+.82*w.z);
            }
            float mixAir=smoothstep(-.026,.767,q.y);
            float rel=dist/width;
            float lobe=1.-rel+(.139+.899*mixAir)*f+.187*wake*curl;
            float gas=smoothstep(.0,.613,lobe)*(1.-smoothstep(1.18,1.484,rel));
            gas*=smoothstep(-.043,.012,q.y)*(1.-smoothstep(67.,106.,k));
            float age=k/12.87;
            float density=(5.4+2.2*pulse)*exp(-.399*age)/(1.+.28*positive);
            float extinction=1.-exp(-gas*dt*density);
            float white=clamp(smoothstep(.126,1.436,k+f*.476+rel*.236)*.86+.138*rel,0.,1.);
            float backlit=clamp(.451+.591*yz.x/width-.254*yz.y/width+.43*f-.274*lightNoise+.216*curl,0.,1.);
            float sunlit=clamp(backlit+.107*(1.-gas),0.,1.);
            vec3 soot=mix(vec3(.095,.123,.159),vec3(.337,.376,.431),sunlit);
            vec3 vapor=mix(vec3(.235,.294,.386),vec3(.949,.879,.846),sunlit);
            vec3 cloud=mix(soot,vapor,white);
            cloud=mix(cloud,vec3(.411,.528,.667),1.-exp(-.00149*h));
            scattered+=transmittance*extinction*cloud;
            transmittance*=1.-extinction;
        }
        result=result*transmittance+scattered;
    }
    // The forward lamp scatters in the air. Projecting the lamp on the
    // viewing ray gives an analytic integral of its short-range halo.
    vec3 lightVector=lamp-eye;
    float lampDepth=dot(lightVector,ray);
    if(lampDepth>.01 && -ray.x>0. && lampDepth<depth+1.1) {
        float offset=length(lightVector-lampDepth*ray);
        float beam=pow(max(0.,-ray.x),2.);
        vec3 scatter=vec3(1.,.548,.21);
        float warmth=.52*exp(-4.87*offset)+.23*exp(-1.04*offset)+.063*exp(-.181*offset);
        result+=scatter*warmth*beam*(1.-smoothstep(.13,1.1,lampDepth-depth));
    }
    // Steam leaking near the cylinders and loose powder in the wheel wake.
    if(t<9.5 || (t>=17.3 && t<22.75)) {
        float g=clamp((1.34-eye.z)*inv.z,0.,depth);
        vec3 q=eye+g*ray;
        float band=exp(-abs(q.y-.179)*1.891)*smoothstep(-19.,-3.,q.x)*(1.-smoothstep(1.5,3.64,q.x));
        float u=q.x+9.74*t;
        float n=sin(u*1.262+sin(q.y*5.63-3.643*t))+sin(u*2.412+.481*t+5.998*q.y);
        float fine=cos(u*5.62-q.y*15.23+sin(t*6.24+q.y*8.));
        float dust=band*(.166+.039*n+.023*fine);
        result=mix(result,vec3(.512,.602,.737),dust);
    }
    // Analytic coverage for thin rails. Filter horizontal and vertical bars
    // separately so the fine ironwork survives the last pull back.
    if(t>=4.75 && (t<14.5 || t>=18.25)) {
        for(int j=0;j<2;j++) {
            float z=j==0?2.54:-2.54;
            float h=(z-eye.z)*inv.z;
            if(h<.01 || h>=depth) continue;
            vec2 v=origin.xy+h*ray.xy;
            if(v.y<-.19 || v.y>1.09 || abs(v.x)>294.) continue;
            float size=max(.003,aperture*h/826.);
            float k=max(.003,size*min(5.,abs(inv.z)));
            float a=abs(mod(v.x+.87,1.74)-.87);
            float b=min(abs(v.y-.795),abs(v.y-.337));
            float crossbar=(1.-smoothstep(.0,.024+.86*size,b))*min(1.,.045/size);
            float upright=(1.-smoothstep(.0,.027+.818*k,a))*min(1.,.057/k)*(1.-smoothstep(.809,.809+size,v.y));
            vec3 color=mix(vec3(.04,.062,.087),vec3(.311,.414,.518),1.-exp(-.00231*h));
            result=mix(result,color,max(crossbar,upright));
        }
    }
    // Falling crystals in the camera frustum. Each layer represents a
    // slice of world space with continuous wind and gravitational settling.
    for(int j=0;j<11;j++) {
        float layer=float(j);
        float h=1.37+.314*layer*layer;
        if(h>depth) break;
        vec3 q=origin+h*ray;
        vec2 pt=vec2(t>18.25 && t<22.75?q.z:q.x,q.y);
        pt.x+=(1.847*t+.136*sin(.952*t+layer))*(t>18.25 && t<22.75?.316:1.);
        pt.y+=(1.34+.492*sin(13.74*layer))*t;
        pt=pt/(.874+.123*layer)+19.713*layer;
        vec2 cell=floor(pt);
        vec3 flake=fract(vec3(cell.xyx)*vec3(.1031,.103,.0973));
        flake+=dot(flake,flake.yzx+33.33);
        flake=fract((flake.xxy+flake.yxx)*flake.zyx);
        vec2 v=fract(pt)-.13-.74*flake.xy;
        float width=.0056+.014*flake.z+.041*(1.-smoothstep(0.,3.,h));
        float dist=length(vec2(.81*v.x-.32*v.y,.79*v.y))*1.31;
        float alpha=(1.-smoothstep(.0,width,dist))*(.043+.28*flake.z);
        float warm=exp(-length(q-lamp)*.287);
        result+=mix(vec3(.663,.793,.94),vec3(1.4,.863,.426),warm)*alpha;
    }
    // A mild shoulder and optical falloff, both local to this one ray.
    result=max(vec3(0.),result);
    result*=1.049-.123*dot(xyt.xy,xyt.xy);
    vec3 over=max(result-.78,vec3(0.));
    return clamp(result-over+.22*(1.-exp(-over/.22)),0.,1.);
}
