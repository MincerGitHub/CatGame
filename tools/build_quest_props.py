"""Generate the small editable props used by the four campus objectives.

No imported models or textures are required. The server alone has a collider;
small desktop items must remain safe to attach to the cat while carrying.
"""
from pathlib import Path
import json
import math

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "scenes/objects"


def vec(values):
    return ", ".join(f"{v:.6f}" for v in values)


class Scene:
    def __init__(self, name):
        self.resources = []
        self.nodes = [f'[node name="{name}" type="Node3D"]\n']
        self.mesh_count = 0

    def mat(self, name, color, metal=0, roughness=.6, emission=False):
        props = (f'albedo_color = Color({vec(color)})\n'
                 f'metallic = {metal}\nroughness = {roughness}\n')
        if emission:
            props += (f'emission_enabled = true\nemission = Color({vec(color)})\n'
                      'emission_energy_multiplier = 1.5\n')
        self.resources.append(f'[sub_resource type="StandardMaterial3D" id="{name}"]\n{props}')

    def mesh(self, name, kind, props, mat, pos=(0, 0, 0), scale=None, rotation=None):
        self.mesh_count += 1
        rid = f"Mesh{self.mesh_count}"
        self.resources.append(f'[sub_resource type="{kind}" id="{rid}"]\n{props}\nmaterial = SubResource("{mat}")\n')
        text = f'[node name="{name}" type="MeshInstance3D" parent="."]\nposition = Vector3({vec(pos)})\n'
        if scale:
            text += f'scale = Vector3({vec(scale)})\n'
        if rotation:
            text += f'rotation = Vector3({vec(rotation)})\n'
        text += f'mesh = SubResource("{rid}")\n'
        self.nodes.append(text)

    def box(self, name, size, mat, pos, rotation=None):
        self.mesh(name, "BoxMesh", f'size = Vector3({vec(size)})', mat, pos, rotation=rotation)

    def cylinder(self, name, radius, height, mat, pos, rotation=None, top=None):
        top = radius if top is None else top
        props = f'top_radius = {top}\nbottom_radius = {radius}\nheight = {height}\nradial_segments = 24'
        self.mesh(name, "CylinderMesh", props, mat, pos, rotation=rotation)

    def sphere(self, name, radius, mat, pos, scale=(1, 1, 1)):
        props = f'radius = {radius}\nheight = {radius * 2}\nradial_segments = 24\nrings = 12'
        self.mesh(name, "SphereMesh", props, mat, pos, scale=scale)

    def torus(self, name, inner, outer, mat, pos, rotation=None, scale=None):
        props = f'inner_radius = {inner}\nouter_radius = {outer}\nrings = 24\nring_segments = 12'
        self.mesh(name, "TorusMesh", props, mat, pos, rotation=rotation, scale=scale)

    def label(self, name, text, pos, font=32, pixel=.0025, color=(.8, .95, 1, 1), rotation=None):
        props = f'position = Vector3({vec(pos)})\npixel_size = {pixel}\nfont_size = {font}\n'
        if rotation:
            props += f'rotation = Vector3({vec(rotation)})\n'
        props += f'modulate = Color({vec(color)})\ntext = {json.dumps(text, ensure_ascii=False)}\noutline_size = 0\n'
        self.nodes.append(f'[node name="{name}" type="Label3D" parent="."]\n{props}')

    def collision(self, size, pos):
        self.resources.append('[sub_resource type="BoxShape3D" id="BodyShape"]\n'
                              f'size = Vector3({vec(size)})\n')
        self.nodes.append('[node name="BodyCollider" type="StaticBody3D" parent="."]\n'
                          'collision_layer = 1\ncollision_mask = 0\n\n'
                          '[node name="CollisionShape3D" type="CollisionShape3D" parent="BodyCollider"]\n'
                          f'position = Vector3({vec(pos)})\nshape = SubResource("BodyShape")\n')

    def save(self, filename):
        text = '[gd_scene format=3]\n\n' + '\n'.join(self.resources) + '\n' + '\n'.join(self.nodes)
        (OUT / (filename + '.tscn')).write_text(text, encoding='utf-8', newline='\n')
        print(filename, self.mesh_count, 'meshes')


def mouse():
    s = Scene('QuestMouse')
    s.mat('Shell', (.10, .12, .16, 1), .2, .35)
    s.mat('Buttons', (.18, .21, .26, 1), .15, .35)
    s.mat('Wheel', (.025, .03, .04, 1))
    s.mat('Accent', (.15, .85, 1, 1), .15, .3, True)
    s.sphere('MouseBody', .06, 'Shell', (0, .035, .005), (1, .58, 1.53))
    for x, name in [(-.026, 'LeftButton'), (.026, 'RightButton')]:
        s.box(name, (.048, .014, .070), 'Buttons', (x, .061, -.035), (-.10, 0, 0))
    s.cylinder('ScrollWheel', .009, .016, 'Wheel', (0, .071, -.045), (0, 0, math.pi / 2))
    s.box('Logo', (.022, .0015, .006), 'Accent', (0, .069, .036))
    s.cylinder('CordLead', .003, .04, 'Wheel', (0, .014, -.098), (math.pi / 2, 0, 0))
    s.cylinder('CordBend', .003, .05, 'Wheel', (.018, .008, -.128), (math.pi / 2, 0, -.7))
    s.cylinder('CordTip', .003, .05, 'Wheel', (.032, .008, -.168), (math.pi / 2, 0, .1))
    s.box('UsbPlug', (.012, .007, .018), 'Buttons', (.034, .009, -.199))
    s.save('quest_mouse')


def server():
    s = Scene('QuestServer')
    s.mat('Cabinet', (.045, .058, .075, 1), .65, .38)
    s.mat('Rail', (.18, .23, .28, 1), .8, .3)
    s.mat('Tray', (.09, .12, .16, 1), .6, .5)
    s.mat('Dark', (.012, .016, .022, 1), .3, .65)
    s.mat('Blue', (.08, .55, .95, 1), .15, .3, True)
    s.mat('Green', (.12, .90, .48, 1), .15, .3, True)
    s.box('Cabinet', (.74, 1.72, .78), 'Cabinet', (0, .94, 0))
    for x in [-.345, .345]:
        s.box('FrontRailL' if x < 0 else 'FrontRailR', (.035, 1.64, .035), 'Rail', (x, .93, .405))
        s.box('FootL' if x < 0 else 'FootR', (.10, .08, .65), 'Dark', (x, .04, 0))
    s.box('FrontTop', (.66, .08, .04), 'Rail', (0, 1.74, .405))
    s.box('FrontBase', (.66, .08, .04), 'Rail', (0, .13, .405))
    s.label('ServerTitle', 'SDUCS  /  SERVER 01', (0, 1.735, .43), 24, .00145)
    for i in range(8):
        y = .28 + i * .155
        s.box(f'ServerTray{i + 1}', (.61, .125, .045), 'Tray', (0, y, .409))
        s.box(f'Vent{i + 1}', (.32, .065, .007), 'Dark', (-.065, y, .435))
        s.box(f'Handle{i + 1}', (.045, .055, .014), 'Rail', (.252, y, .442))
        s.sphere(f'StatusLed{i + 1}', .008, 'Green' if i % 3 else 'Blue', (-.275, y, .443), (1, 1, .5))
    for i, x in enumerate([-.17, .17]):
        s.cylinder(f'FanInset{i + 1}', .125, .012, 'Dark', (x, 1.59, .424), (math.pi / 2, 0, 0))
        s.torus(f'FanRing{i + 1}', .108, .115, 'Rail', (x, 1.59, .437), (math.pi / 2, 0, 0))
        s.cylinder(f'FanHub{i + 1}', .022, .018, 'Rail', (x, 1.59, .440), (math.pi / 2, 0, 0))
        for angle in [0, math.pi / 3, 2 * math.pi / 3]:
            s.box(f'FanBlade{i + 1}_{round(angle * 100)}', (.17, .018, .009), 'Rail', (x, 1.59, .44), (0, 0, angle))
    s.collision((.74, 1.8, .78), (0, .9, 0))
    s.save('quest_server')


def key():
    s = Scene('QuestKey')
    s.mat('Brass', (.88, .64, .17, 1), .8, .26)
    s.mat('Tag', (.12, .38, .58, 1), .1, .6)
    s.torus('KeyBow', .024, .040, 'Brass', (0, .012, -.05), scale=(1, .5, 1))
    s.box('Stem', (.016, .014, .105), 'Brass', (0, .012, .025))
    s.box('Tooth1', (.042, .014, .012), 'Brass', (.012, .012, .065))
    s.box('Tooth2', (.032, .014, .012), 'Brass', (.008, .012, .043))
    s.box('RoomTag', (.055, .006, .038), 'Tag', (.073, .006, -.048))
    s.label('TagText', 'SR', (.073, .011, -.048), 18, .001, (.85, .95, 1, 1), (-math.pi / 2, 0, 0))
    s.save('quest_key')


def bell():
    s = Scene('QuestBell')
    s.mat('Base', (.55, .34, .09, 1), .75, .3)
    s.mat('Dome', (.75, .8, .84, 1), .85, .2)
    s.mat('Button', (.16, .18, .21, 1), .7, .35)
    s.cylinder('Base', .10, .025, 'Base', (0, .0125, 0))
    s.cylinder('Rim', .087, .017, 'Dome', (0, .034, 0))
    s.sphere('BellDome', .083, 'Dome', (0, .047, 0), (1, .90, 1))
    s.cylinder('Stem', .012, .038, 'Button', (0, .127, 0))
    s.cylinder('PressButton', .032, .014, 'Dome', (0, .153, 0))
    s.save('quest_bell')


def terminal():
    s = Scene('QuestRepairTerminal')
    s.mat('Frame', (.035, .05, .075, 1), .35, .4)
    s.mat('Screen', (.025, .10, .15, 1), .05, .5, True)
    s.mat('Accent', (.08, .72, .92, 1), .1, .4, True)
    # Screen overlay for an existing laboratory computer; origin is its center.
    s.box('MonitorFrame', (.48, .30, .018), 'Frame', (0, 0, 0))
    s.box('Screen', (.45, .272, .004), 'Screen', (0, 0, .011))
    s.box('HeaderAccent', (.42, .003, .002), 'Accent', (0, .071, .014))
    s.label('TerminalTitle', 'SDUCS  /  SERVICES', (0, .106, .015), 24, .0016, (.72, .94, 1, 1))
    s.label('Status', '教务系统\n连接中断', (0, -.006, .015), 24, .0023, (1, .52, .38, 1))
    s.label('TerminalHint', '[ E ]  恢复服务', (0, -.110, .015), 20, .0018, (.35, .95, .73, 1))
    s.save('quest_repair_terminal')


def delivery():
    s = Scene('QuestDelivery')
    s.mat('Mat', (.16, .32, .31, 1), 0, .85)
    s.mat('Edge', (.42, .67, .56, 1), 0, .8)
    s.mat('Paw', (.85, .91, .74, 1), 0, .85)
    s.cylinder('DeliveryMat', .48, .018, 'Mat', (0, .009, 0))
    s.torus('MatEdge', .445, .465, 'Edge', (0, .015, 0), scale=(1, .45, 1))
    s.sphere('PawPad', .105, 'Paw', (0, .021, .07), (1, .035, .9))
    for i, (x, z) in enumerate([(-.13, -.055), (-.05, -.12), (.05, -.12), (.13, -.055)]):
        s.sphere(f'PawToe{i + 1}', .043, 'Paw', (x, .021, z), (1, .08, 1.15))
    s.label('DeliveryLabel', '鼠标放这里', (0, .026, .30), 28, .003, (.87, .98, .89, 1), (-math.pi / 2, 0, 0))
    s.save('quest_delivery')


if __name__ == '__main__':
    for build in [mouse, server, key, bell, terminal, delivery]:
        build()
