"""Blender 5.2 background authoring; original Grey Crown low-poly GLBs.
Run: blender --background --python scripts/generate_models.py
One standalone mesh per file, applied transforms, origin at ground centre,
metres, Blender Z-up -> glTF/Godot Y-up. No external models or textures.
"""
import bpy
import json
import math
import struct
from pathlib import Path
from mathutils import Matrix, Vector, Quaternion

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/models'
OUT.mkdir(parents=True,exist_ok=True)
PALETTE={
 'ink':'111c2c','slate':'28394b','sage':'8ca9a3','gold':'d4b079','rust':'d5714d','ivory':'ede2c8',
 'stone':'758a89','stone_dark':'52686c','wood':'745344','wood_light':'a27c57','wood_dark':'463b38',
 'roof':'9b5446','roof_light':'be755a','roof_dark':'713e3c','plaster':'c2b59c',
 'pine':'355c50','pine_light':'4f7960','leaf':'687e53','leaf_light':'8b9a62',
 'glass':'476b79','iron':'3d515c','flame':'f2bd6b','coal':'ae503a','banner':'85516a',
}
MATS={}


def linear(v):return v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4

def materials():
    for name,h in PALETTE.items():
        color=[linear(int(h[i:i+2],16)/255) for i in (0,2,4)]
        mat=bpy.data.materials.new('GreyCrown_'+name);mat.diffuse_color=(*color,1)
        mat.use_nodes=True
        bs=next((n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if bs is None:
            bs=mat.node_tree.nodes.new('ShaderNodeBsdfPrincipled')
            output=next((n for n in mat.node_tree.nodes if n.type=='OUTPUT_MATERIAL'),None)
            if output is None:output=mat.node_tree.nodes.new('ShaderNodeOutputMaterial')
            mat.node_tree.links.new(bs.outputs['BSDF'],output.inputs['Surface'])
        bs.inputs['Base Color'].default_value=(*color,1)
        bs.inputs['Roughness'].default_value=.78 if name not in ('iron','gold','glass') else .36
        bs.inputs['Metallic'].default_value=.65 if name in ('iron','gold') else 0
        if name in ('flame','coal'):
            bs.inputs['Emission Color'].default_value=(*color,1)
            bs.inputs['Emission Strength'].default_value=1.4 if name=='flame' else .3
        MATS[name]=mat


def mat(obj,name):obj.data.materials.append(MATS[name]);return obj

def cube(name,loc,scale,material,bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    obj=bpy.context.object;obj.name=name;obj.dimensions=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    mat(obj,material)
    if bevel:
        mod=obj.modifiers.new('Hand-hewn_edges','BEVEL');mod.width=bevel;mod.segments=1
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return obj


def cyl(name,loc,radius,depth,material,vertices=12,radius2=None):
    if radius2 is None:bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=radius,depth=depth,location=loc)
    else:bpy.ops.mesh.primitive_cone_add(vertices=vertices,radius1=radius,radius2=radius2,depth=depth,location=loc)
    obj=bpy.context.object;obj.name=name;return mat(obj,material)


def mesh(name,verts,faces,material):
    data=bpy.data.meshes.new(name);data.from_pydata(verts,[],faces);data.update()
    obj=bpy.data.objects.new(name,data);bpy.context.collection.objects.link(obj);mat(obj,material)
    return obj


def beam(name,a,b,r,material,vertices=8):
    a,b=Vector(a),Vector(b);delta=b-a
    obj=cyl(name,(a+b)/2,r,delta.length,material,vertices)
    obj.rotation_euler=delta.to_track_quat('Z','Y').to_euler()
    return obj


def house():
    # 1.8m walls, six hand-hewn foundation courses, visible timber cross-bracing.
    cube('stone_plinth',(0,0,.09),(1.9,1.7,.18),'stone_dark',.025)
    cube('warm_plaster',(0,0,.99),(1.8,1.6,1.62),'plaster',.025)
    for y in (-.816,.816):
        for row in range(2):
            for k in range(5):
                x=-.72+k*.36+(row%2)*.025
                cube('foundation_block',(x,y,.22+row*.16),(.34,.045,.145),'stone' if (k+row)%2 else 'stone_dark',.01)
    for x in (-.91,.91):
        for y in (-.81,.81):cube('corner_oak',(x,y,1.02),(.11,.11,1.72),'wood_dark',.01)
    for y in (-.82,.82):
        cube('eave_beam',(0,y,1.78),(1.94,.1,.12),'wood_dark')
        cube('waist_beam',(0,y,.6),(1.83,.08,.09),'wood')
        for x in (-.52,.52):
            beam('diagonal_timber',(x-.25,y,.65),(x+.25,y,1.65),.035,'wood',4)
    # Ridge roof prism, real thickness and individual terracotta tile rows.
    mesh('gable_roof',[(-1.05,-.99,1.78),(1.05,-.99,1.78),(-1.05,0,2.49),(1.05,0,2.49),
                       (-1.05,.99,1.78),(1.05,.99,1.78),(-1.05,0,1.78),(1.05,0,1.78)],
         [(0,1,3,2),(2,3,5,4),(0,2,4,6),(1,7,5,3),(0,4,5,1)],'roof_dark')
    for side in (-1,1):
        for row in range(6):
            ya=side*(row/6*.98);yb=side*((row+1)/6*.98)
            za=2.5-abs(ya)*.72;zb=2.5-abs(yb)*.72
            for col in range(9):
                xa=-1.045+col*.232;xb=xa+.222
                mesh('individual_roof_tile',[(xa,ya,za+.012),(xb,ya,za+.012),
                     (xb,yb,zb+.012),(xa,yb,zb+.012),((xa+xb)/2,ya,za+.027),((xa+xb)/2,yb,zb+.027)],
                     [(0,4,5,3),(4,1,2,5)],('roof','roof_light','roof_dark')[(col+row*2)%3])
    # Door front is -Y in Blender -> +Z in Godot.
    cube('door_recess',(0,-.821,.78),(.48,.035,1.16),'wood_dark')
    for k in range(4):cube('door_plank',(-.177+k*.118,-.846,.78),(.108,.025,1.12),'wood' if k%2 else 'wood_light')
    for z in (.38,1.16):cube('door_iron_strap',(0,-.87,z),(.45,.025,.045),'iron')
    cube('lintel',(0,-.86,1.4),(.62,.14,.13),'wood_dark',.012)
    cyl('door_latch',(.14,-.89,.8),.025,.035,'gold',8).rotation_euler[0]=math.pi/2
    # Two side windows, translucent-looking opaque blue panes are export-stable.
    for x in (-.925,.925):
        cube('window_frame',(x,0,1.22),(.045,.63,.63),'wood_dark')
        cube('blue_window',(x+(.028 if x>0 else -.028),0,1.22),(.025,.51,.51),'glass')
        cube('window_mullion',(x+(.05 if x>0 else -.05),0,1.22),(.03,.045,.56),'ivory')
        cube('window_crossbar',(x+(.05 if x>0 else -.05),0,1.22),(.03,.56,.045),'ivory')
        cube('window_sill',(x,0,.88),(.19,.73,.08),'wood_light')
    cube('threshold',(0,-.96,.10),(.7,.25,.2),'stone',.025)


def pine():
    cyl('pine_trunk',(0,0,.75),.105,1.5,'wood',9,radius2=.065)
    for z,r,h in ((.85,.52,.9),(1.27,.44,.91),(1.67,.35,.8),(2.03,.25,.65),(2.3,.14,.4)):
        obj=cyl('tiered_pine_needles',(0,0,z),r,h,'pine',9,radius2=.015)
        obj.data.materials.append(MATS['pine_light'])
        for face in obj.data.polygons:face.material_index=1 if face.normal.x<-.15 else 0
    for a in range(5):
        angle=a*math.tau/5
        beam('ground_root',(0,0,.15),(.19*math.cos(angle),.19*math.sin(angle),.025),.035,'wood_dark')


def tree():
    cyl('oak_trunk',(0,0,.67),.13,1.34,'wood',9,radius2=.085)
    for a in range(5):
        theta=a*math.tau/5
        end=(.35*math.cos(theta),.35*math.sin(theta),1.62+(.15 if a%2 else 0))
        beam('oak_branch',(0,0,.8+a*.07),end,.065,'wood')
    for x,y,z,r in ((-.26,0,1.82,.51),(.27,.1,1.91,.48),(0,-.27,1.94,.46),(0,.2,2.02,.46),(0,0,2.21,.38)):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1,radius=r,location=(x,y,z))
        obj=bpy.context.object;obj.name='faceted_leaf_cluster';mat(obj,'leaf');obj.data.materials.append(MATS['leaf_light'])
        for face in obj.data.polygons:face.material_index=1 if face.normal.z>.25 else 0
    for a in range(5):
        theta=a*math.tau/5
        beam('oak_root',(0,0,.15),(.24*math.cos(theta),.24*math.sin(theta),.025),.042,'wood_dark')


def pillar():
    cube('temple_base',(0,0,.09),(.78,.78,.18),'stone_dark',.035)
    cube('plinth',(0,0,.23),(.64,.64,.16),'stone',.022)
    cyl('bottom_ring',(0,0,.36),.32,.1,'ivory',16)
    cyl('shaft',(0,0,1.15),.235,1.52,'stone',16,radius2=.205)
    for k in range(12):
        theta=k*math.tau/12
        beam('column_flute',(.221*math.cos(theta),.221*math.sin(theta),.47),(.192*math.cos(theta),.192*math.sin(theta),1.83),.018,'sage',6)
    cyl('neck_gold_band',(0,0,1.89),.24,.07,'gold',16)
    cyl('capital',(0,0,2.02),.28,.18,'ivory',12,radius2=.34)
    cube('abacus',(0,0,2.18),(.72,.72,.16),'stone',.025)
    for x,y in ((-.22,-.22),(.22,-.22),(-.22,.22),(.22,.22)):
        cube('capital_inlay',(x,y,2.27),(.13,.13,.025),'gold',.005)


def boat():
    # Hollow clinker hull; five longitudinal stations with a sharp bow.
    stations=[(-1.15,.025,.55),(-.78,.35,.45),(0,.43,.42),(.78,.32,.46),(1.14,.035,.57)]
    for s in range(len(stations)-1):
        y0,w0,z0=stations[s];y1,w1,z1=stations[s+1]
        for side in (-1,1):
            for row in range(3):
                f0=row/3;f1=(row+1)/3
                # From keel to outward gunwale; visible horizontal plank seams.
                verts=[(side*(.06+w0*f0),y0,.04+(z0-.04)*f0),(side*(.06+w1*f0),y1,.04+(z1-.04)*f0),
                       (side*(.06+w1*f1),y1,.04+(z1-.04)*f1),(side*(.06+w0*f1),y0,.04+(z0-.04)*f1)]
                obj=mesh('hull_plank',verts,[(0,1,2,3)],'wood' if row%2 else 'wood_light')
                mod=obj.modifiers.new('plank_thickness','SOLIDIFY');mod.thickness=.035
                bpy.context.view_layer.objects.active=obj;obj.select_set(True);bpy.ops.object.modifier_apply(modifier=mod.name);obj.select_set(False)
            beam('gunwale',(side*(.06+w0),y0,z0),(side*(.06+w1),y1,z1),.032,'wood_dark')
    cube('keel',(0,0,.035),(.12,2.18,.07),'wood_dark',.015)
    for y in (-.62,-.12,.43):cube('rowing_bench',(0,y,.37),(.70,.18,.055),'wood_light',.01)
    cyl('mast',(0,.1,1.02),.035,1.82,'wood',8)
    beam('sail_yard',(-.54,.1,1.65),(.53,.1,1.65),.025,'wood_dark')
    mesh('ivory_linen_sail',[(-.5,.1,1.63),(0,.18,1.63),(.5,.1,1.63),(-.42,.12,.73),(0,.29,.68),(.42,.12,.73)],
         [(0,1,4,3),(1,2,5,4)],'ivory')
    # Narrow crown-coloured sewn stripe is geometry, not an external texture.
    mesh('sail_patch',[(-.12,.25,1.3),(.12,.25,1.3),(.12,.29,.95),(-.12,.29,.95)],[(0,1,2,3)],'rust')
    for side in (-1,1):
        beam('oar_shaft',(side*.28,-.35,.5),(side*.82,-.8,.16),.022,'wood')
        paddle=cube('oar_blade',(side*.84,-.82,.14),(.11,.28,.035),'wood_light',.02);paddle.rotation_euler[2]=-side*.65


def gate():
    # Opening stays physically empty; arch blocks are independent trapezoids.
    for side in (-1,1):
        cube('gate_tower',(side*.99,0,1.05),(.7,.85,2.1),'stone',.025)
        cube('tower_foot',(side*.99,0,.1),(.78,.94,.2),'stone_dark',.02)
        for z in (.48,.95,1.42,1.89):cube('masonry_course',(side*.99,-.435,z),(.68,.025,.026),'stone_dark')
        for x in (side*.99-.22,side*.99+.22):cube('tower_merlon',(x,0,2.27),(.23,.85,.34),'stone',.015)
        for z in (.75,1.42):cube('arrow_slit',(side*.99,-.444,z),(.065,.015,.28),'ink')
    # Semicircular arch from 1.35m spring height, inner radius .64.
    for k in range(9):
        a0=k*math.pi/9;a1=(k+1)*math.pi/9
        verts=[]
        for y in (-.39,.39):
            verts += [(r*math.cos(a),y,1.35+r*math.sin(a)) for r,a in ((.64,a0),(.64,a1),(.88,a1),(.88,a0))]
        mesh('arch_voussoir',verts,[(0,1,2,3),(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],'ivory' if k%2 else 'stone_dark')
    cube('top_walk',(0,0,2.23),(1.5,.8,.15),'stone_dark')
    for x in (-.47,0,.47):cube('parapet_merlon',(x,.27,2.46),(.23,.24,.32),'stone',.01)
    # Raised portcullis only at arch ceiling; no unadvertised collision wall.
    for x in (-.4,-.2,0,.2,.4):cube('raised_grille',(x,.24,1.95),(.025,.025,.45),'iron')
    cube('gate_header_band',(0,-.43,2.18),(1.2,.06,.10),'gold')


def torch():
    cyl('brazier_foot',(0,0,.045),.24,.09,'stone_dark',8)
    for k in range(3):
        a=k*math.tau/3
        beam('tripod_leg',(.19*math.cos(a),.19*math.sin(a),.08),(.11*math.cos(a+.2),.11*math.sin(a+.2),.87),.028,'iron')
    cyl('brazier_bowl',(0,0,.83),.16,.22,'iron',10,radius2=.28)
    cyl('brazier_lip',(0,0,.95),.29,.055,'gold',10)
    cyl('embers',(0,0,.979),.245,.015,'coal',10)
    for k,(x,y,z,r,h) in enumerate(((0,0,1.16,.12,.43),(-.09,.02,1.10,.08,.31),(.08,.06,1.15,.075,.42))):
        obj=cyl('sculpted_flame',(x,y,z),r,h,'flame' if k!=1 else 'rust',5,radius2=0)
        obj.rotation_euler[1]=.19*(k-1)


def crate():
    cube('chest_base',(0,0,.065),(.8,.56,.13),'wood_dark',.018)
    cube('chest_body',(0,0,.30),(.76,.53,.44),'wood',.018)
    # Curved coopered lid: eight radial stave segments.
    for k in range(8):
        a0=k*math.pi/8;a1=(k+1)*math.pi/8
        verts=[]
        for x in (-.39,.39):
            verts.extend([(x,.28*math.cos(a),.49+.22*math.sin(a)) for a in (a0,a1)])
        mesh('lid_stave',verts,[(0,1,3,2)],'wood_light' if k%2 else 'wood')
    for x in (-.395,.395):
        v=[(x,0,.49)]+[(x,.28*math.cos(k*math.pi/8),.49+.22*math.sin(k*math.pi/8)) for k in range(9)]
        mesh('lid_end',v,[(0,k,k+1) for k in range(1,9)],'wood_dark')
    for x in (-.26,.26):
        for y in (-.28,.28):cube('chest_band',(x,y,.3),(.055,.025,.47),'gold')
        for k in range(8):
            a0=k*math.pi/8;a1=(k+1)*math.pi/8
            mesh('lid_metal_band',[(x-.028,.286*math.cos(a0),.49+.228*math.sin(a0)),(x+.028,.286*math.cos(a0),.49+.228*math.sin(a0)),
                 (x+.028,.286*math.cos(a1),.49+.228*math.sin(a1)),(x-.028,.286*math.cos(a1),.49+.228*math.sin(a1))],[(0,1,2,3)],'gold')
    cube('lock_plate',(0,-.29,.43),(.13,.035,.17),'gold',.012)
    cube('keyhole',(0,-.311,.43),(.025,.008,.065),'ink')
    for x in (-.26,.26):
        for z in (.14,.43):
            cyl('rivet',(x,-.305,z),.014,.02,'ivory',6).rotation_euler[0]=math.pi/2


def banner():
    cyl('banner_plinth',(0,0,.055),.24,.11,'stone_dark',8)
    cyl('flag_pole',(0,0,1.22),.035,2.36,'wood',10)
    cyl('pole_finial',(0,0,2.45),.07,.18,'gold',6,radius2=0)
    beam('crossbar',(-.48,0,2.21),(.48,0,2.21),.027,'gold')
    verts=[]
    for row in range(6):
        for col in range(7):
            x=-.43+col*.143333;y=.07*math.sin(col*.9+row*.5);z=2.17-row*.19
            if row==5:z-=.15*(1-abs(x)/.43)
            verts.append((x,y,z))
    faces=[]
    for row in range(5):
        for col in range(6):
            i=row*7+col;faces.append((i,i+1,i+8,i+7))
    cloth=mesh('woven_banner',verts,faces,'banner')
    cloth.data.materials.append(MATS['rust'])
    for p in cloth.data.polygons:p.material_index=1 if p.center.x<-.28 else 0
    # Geometric crown insignia with three peaks, following the front of the cloth.
    mesh('crown_emblem',[(-.23,-.09,1.68),(-.23,-.09,1.91),(-.12,-.09,1.82),(0,-.09,1.98),
         (.12,-.09,1.82),(.23,-.09,1.91),(.23,-.09,1.68)],[(0,1,2,3,4,5,6)],'gold')
    beam('hem_gold',(-.42,-.03,1.23),(0,-.03,1.07),.012,'gold',6)
    beam('hem_gold',(0,-.03,1.07),(.42,-.03,1.23),.012,'gold',6)


BUILDERS={'house':house,'pine':pine,'tree':tree,'pillar':pillar,'boat':boat,'gate':gate,'torch':torch,'crate':crate,'banner':banner}


def read_glb_checks(path):
    raw=path.read_bytes();magic,version,total=struct.unpack_from('<4sII',raw,0)
    assert magic==b'glTF' and version==2 and total==len(raw)
    size,kind=struct.unpack_from('<II',raw,12);assert kind==0x4E4F534A
    gltf=json.loads(raw[20:20+size].decode('utf-8'))
    mins=Vector((float('inf'),)*3);maxs=Vector((-float('inf'),)*3)
    triangles=0;vertices=0
    def visit(index,parent):
        nonlocal triangles,vertices,mins,maxs
        node=gltf['nodes'][index]
        if 'matrix' in node:
            m=node['matrix'];local=Matrix([[m[c*4+r] for c in range(4)] for r in range(4)])
        else:
            tr=Vector(node.get('translation',[0,0,0]));q=node.get('rotation',[0,0,0,1]);sc=node.get('scale',[1,1,1])
            local=Matrix.Translation(tr)@Quaternion((q[3],q[0],q[1],q[2])).to_matrix().to_4x4()@Matrix.Diagonal(Vector((*sc,1)))
        world=parent@local
        if 'mesh' in node:
            for primitive in gltf['meshes'][node['mesh']]['primitives']:
                a=gltf['accessors'][primitive['attributes']['POSITION']]
                vertices+=a['count']
                if 'indices' in primitive:triangles+=gltf['accessors'][primitive['indices']]['count']//3
                else:triangles+=a['count']//3
                for x in (a['min'][0],a['max'][0]):
                    for y in (a['min'][1],a['max'][1]):
                        for z in (a['min'][2],a['max'][2]):
                            p=world@Vector((x,y,z))
                            for k in range(3):mins[k]=min(mins[k],p[k]);maxs[k]=max(maxs[k],p[k])
        for child in node.get('children',[]):visit(child,world)
    for node in gltf['scenes'][gltf.get('scene',0)]['nodes']:visit(node,Matrix.Identity(4))
    dims=maxs-mins
    checks={'valid_glb2':True,'standalone_embedded':not any('uri' in b for b in gltf.get('buffers',[])),
        'up_axis':'Y','aabb_min_godot':[round(x,6) for x in mins],'aabb_max_godot':[round(x,6) for x in maxs],
        'dimensions_godot_xyz_m':[round(x,6) for x in dims],
        'origin_godot_xyz_m':[0,0,0], 'origin_on_ground':abs(mins.y)<1e-5,
        'centered_xz':abs((mins.x+maxs.x)/2)<1e-5 and abs((mins.z+maxs.z)/2)<1e-5,
        'triangles':triangles,'exported_vertices':vertices,'low_poly_budget':triangles<12000,
        'materials':len(gltf.get('materials',[])),'has_materials':bool(gltf.get('materials')),
        'normals_present':all('NORMAL' in p['attributes'] for m in gltf.get('meshes',[]) for p in m['primitives']),
        'uvs_present':all('TEXCOORD_0' in p['attributes'] for m in gltf.get('meshes',[]) for p in m['primitives']),
        'nonzero_dimensions':all(x>.01 for x in dims)}
    return checks


def build(name,builder):
    bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
    builder()
    if name=='tree':
        # Broadleaf canopy fits a one-tile prop footprint while keeping its height.
        for part in bpy.context.scene.objects:
            if part.type=='MESH':
                part.location.x*=.78;part.location.y*=.78
                part.scale.x*=.78;part.scale.y*=.78
    bpy.ops.object.select_all(action='DESELECT')
    objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
    for o in objects:o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    bpy.ops.object.join();obj=bpy.context.object;obj.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    # Centre the footprint and place the lowest vertex at exactly Z=0.
    coords=[v.co for v in obj.data.vertices]
    lo=Vector(tuple(min(v[k] for v in coords) for k in range(3)));hi=Vector(tuple(max(v[k] for v in coords) for k in range(3)))
    shift=Vector(((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z))
    for v in obj.data.vertices:v.co-=shift
    bpy.context.scene.cursor.location=(0,0,0)
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.025)
    bpy.ops.object.mode_set(mode='OBJECT')
    # Double-sided fabric and open architectural details retain visibility from either side.
    for material in obj.data.materials:material.use_backface_culling=False
    bpy.context.scene.unit_settings.system='METRIC';bpy.context.scene.unit_settings.scale_length=1
    path=OUT/f'{name}.glb'
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_yup=True,
                               export_apply=True,export_materials='EXPORT',export_texcoords=True,export_normals=True,
                               export_animations=False,export_cameras=False,export_lights=False)
    checks=read_glb_checks(path)
    passed=all(v for v in checks.values() if isinstance(v,bool))
    if not passed:raise RuntimeError(f'{name} failed: {checks}')
    print(f'MODEL {name}: Godot XYZ {checks["dimensions_godot_xyz_m"]}; origin [0,0,0]; tris {checks["triangles"]}',flush=True)
    return {'id':name,'path':path.relative_to(ROOT).as_posix(),'kind':'model','source':'Original procedural','license':'CC0-1.0',
            'authoring':'Original Blender bpy geometry, Grey Crown palette; no external media',
            'dimensions':checks['dimensions_godot_xyz_m'],'units':'meters','pivot':'ground centre',
            'source_up_axis':'Blender +Z','export_up_axis':'glTF / Godot +Y','checks':checks,'technical_checks_passed':passed}


def main():
    materials();entries=[build(name,builder) for name,builder in BUILDERS.items()]
    path=ROOT/'assets/assets-manifest.json'
    data=json.loads(path.read_text(encoding='utf-8')) if path.exists() else {'schema_version':2,'assets':[]}
    data['assets']=[e for e in data['assets'] if e.get('kind')!='model']+entries
    data['technical_checks_passed']=all(e['technical_checks_passed'] for e in data['assets'])
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2),encoding='utf-8')
    reportpath=ROOT/'tests/assets_report.json';reportpath.parent.mkdir(parents=True,exist_ok=True)
    report=json.loads(reportpath.read_text(encoding='utf-8')) if reportpath.exists() else {}
    report['assets']=[{k:e[k] for k in ('id','kind','path','checks','technical_checks_passed')} for e in data['assets']]
    report['counts']={k:sum(e['kind']==k for e in data['assets']) for k in ('sprite','portrait','tile','music','sfx','model')}
    report['technical_checks_passed']=data['technical_checks_passed']
    reportpath.write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    print('All nine standalone GLBs exported and re-read successfully.',flush=True)

if __name__=='__main__':main()
