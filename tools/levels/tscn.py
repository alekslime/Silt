"""Small helper for writing Godot .tscn files from Python level generators."""
import math


def tr(x=0.0, y=0.0, z=0.0, yaw=0.0, pitch=0.0, roll=0.0, scale=1.0):
    """Transform3D text. Rotation is yaw (Y), then pitch (X), then roll (Z), in degrees."""
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    cr, sr = math.cos(math.radians(roll)), math.sin(math.radians(roll))
    ry = [[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]
    rx = [[1, 0, 0], [0, cp, -sp], [0, sp, cp]]
    rz = [[cr, -sr, 0], [sr, cr, 0], [0, 0, 1]]

    def mul(a, b):
        return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
    m = mul(mul(ry, rx), rz)
    vals = [m[i][j] * scale for i in range(3) for j in range(3)] + [x, y, z]
    return "Transform3D(" + ", ".join(f"{v:.6g}" if abs(v) > 1e-9 else "0" for v in vals) + ")"


def vec3(x, y, z):
    return f"Vector3({x:.6g}, {y:.6g}, {z:.6g})"


class Scene:
    def __init__(self):
        self.exts = []
        self.subs = []
        self.nodes = []

    def ext(self, kind, path):
        for i, (k, p) in enumerate(self.exts):
            if p == path:
                return f'ExtResource("{i + 1}")'
        self.exts.append((kind, path))
        return f'ExtResource("{len(self.exts)}")'

    def sub(self, kind, sid, props):
        body = "".join(f"{k} = {v}\n" for k, v in props.items())
        self.subs.append(f'[sub_resource type="{kind}" id="{sid}"]\n{body}')
        return f'SubResource("{sid}")'

    def node(self, name, kind=None, parent=".", instance=None, props=None):
        head = f'[node name="{name}"'
        if kind:
            head += f' type="{kind}"'
        if parent is not None:
            head += f' parent="{parent}"'
        if instance:
            head += f" instance={instance}"
        head += "]"
        body = "".join(f"{k} = {v}\n" for k, v in (props or {}).items())
        self.nodes.append(head + "\n" + body)

    def write(self, path):
        out = ["[gd_scene format=3]\n"]
        out += [f'[ext_resource type="{k}" path="{p}" id="{i + 1}"]' for i, (k, p) in enumerate(self.exts)]
        out.append("")
        out += self.subs
        out += self.nodes
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(out[0] + "\n" + "\n".join(out[1:]))
        return len(self.nodes)
