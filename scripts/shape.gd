class_name Shape
## A small modelling kit for things built in code: skins, mouldings, plates, tubes and discs that all end up in one mesh.
## Everything is closed, faces outwards by itself, and is smooth up to a crease of about 40 degrees.
## Each vertex carries: UV what skin() was told, UV2.x the z it bends around (see ski.gdshader), UV2.y the material number, COLOR.r how much sky it sees.

const CREASE := 0.77
var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var col := PackedColorArray(); var ix := PackedInt32Array()
var side := 1.0                      ## -1: everything you add is mirrored left to right
var pivot := NAN                     ## stiff parts turn as a whole around this z. NAN: soft, bends with what it is on
var shade := Vector2(-2.0, -1.0)     ## below x it is dark in there, above y it is open

func _put(p: Vector3, m: Vector3, t: Vector2, mat: int) -> int:
	v.append(Vector3(p.x * side, p.y, p.z)); n.append(Vector3(m.x * side, m.y, m.z)); uv.append(Vector2(t.x, t.y)); uv2.append(Vector2(p.z if is_nan(pivot) else pivot, mat)); col.append(Color(lerpf(0.25, 1.0, smoothstep(shade.x, shade.y, p.y)), 1, 1)); return v.size() - 1
func _face(a: int, b: int, c: int, turned: bool) -> void:
	if turned != (side < 0.0): ix.append_array([a, b, c])
	else: ix.append_array([a, c, b])

## A skin over rings of points, all with the same count. mat: one material, a PackedInt32Array with one for each step around the ring, or an Array with one for each step from ring to ring. wide: half width of each ring, for the graphics
func skin(rings: Array, mat: Variant, ends := true, wide := PackedFloat32Array()) -> void:
	var S := rings.size(); var K: int = rings[0].size(); var q := PackedVector3Array(); q.resize((S - 1) * K); var big := PackedFloat32Array(); big.resize(q.size()); var mids := PackedVector3Array(); var out := 0.0
	for r: PackedVector3Array in rings:
		var c := Vector3.ZERO
		for p in r: c += p
		mids.append(c / K)
	for s in S - 1:
		var r0: PackedVector3Array = rings[s]; var r1: PackedVector3Array = rings[s + 1]; var c := (mids[s] + mids[s + 1]) * 0.5
		for k in K:
			var j := (k + 1) % K; var f := (r1[j] - r0[k]).cross(r1[k] - r0[j]) * 0.5; out += f.dot((r0[k] + r0[j] + r1[k] + r1[j]) * 0.25 - c); var l := f.length(); big[s * K + k] = l; q[s * K + k] = f / maxf(l, 1e-12)
	var sg := 1.0 if out > 0.0 else -1.0
	for s in S - 1: for k in K:
		var i := s * K + k; if big[i] < 1e-9: continue
		var f := q[i]; var id := PackedInt32Array(); var m: int = mat if mat is int else (mat[k] if mat is PackedInt32Array else mat[s])
		for e in 4:
			var cs := s + (1 if e >= 2 else 0); var ck := (k + (1 if e == 1 or e == 2 else 0)) % K; var a := Vector3.ZERO
			for ds in [cs - 1, cs]:
				if ds < 0 or ds > S - 2: continue
				for dk in [(ck + K - 1) % K, ck]:
					var o: int = ds * K + dk; if q[o].dot(f) > CREASE: a += q[o] * big[o]
			var p: Vector3 = rings[cs][ck]; id.append(_put(p, a.normalized() * sg, Vector2(p.x / maxf(wide[cs], 0.001), wide[cs]) if wide.size() else Vector2.ZERO, m))
		_face(id[0], id[1], id[2], sg < 0.0); _face(id[0], id[2], id[3], sg < 0.0)
	if not ends: return
	for e in 2:
		var r: PackedVector3Array = rings[0 if e == 0 else S - 1]; var c := mids[0 if e == 0 else S - 1]; var up := Vector3.ZERO; var m: int = mat if mat is int else mat[0 if e == 0 else -1]
		for k in K: up += (r[k] - c).cross(r[(k + 1) % K] - c)
		if up.length() < 1e-9: continue
		up = up.normalized(); var away := mids[1] - c if e == 0 else mids[S - 2] - c; var t := up.dot(away) > 0.0; if t: up = -up
		var o := _put(c, up, Vector2.ZERO, m); var id := PackedInt32Array()
		for p in r: id.append(_put(p, up, Vector2.ZERO, m))
		for k in K: _face(o, id[k], id[(k + 1) % K], t)

## A flat outline (x, y of poly are x, z of xf) with thickness h and bevelled rims. foot: the underside is seen too
func plate(poly: PackedVector2Array, xf: Transform3D, h: float, bevel: float, mat: int, foot := false, top := -1) -> void:
	var small := inset(poly, bevel); var rings := []
	for q in ([[small, 0.0], [poly, bevel], [poly, h - bevel], [small, h]] if foot else [[poly, 0.0], [poly, h - bevel], [small, h]]):
		var r := PackedVector3Array()
		for p: Vector2 in q[0]: r.append(xf * Vector3(p.x, q[1], p.y))
		rings.append(r)
	skin(rings, mat, false); var tri := Geometry2D.triangulate_polygon(poly); var up := xf.basis.y.normalized()
	for e in (2 if foot else 1):
		var r: PackedVector3Array = rings[-1] if e == 0 else rings[0]; var id := PackedInt32Array(); var m := up if e == 0 else -up
		for p in r: id.append(_put(p, m, Vector2.ZERO, top if top >= 0 and e == 0 else mat))
		for t in range(0, tri.size(), 3): _face(id[tri[t]], id[tri[t + 1]], id[tri[t + 2]], (r[tri[t + 1]] - r[tri[t]]).cross(r[tri[t + 2]] - r[tri[t]]).dot(m) < 0.0)

## A moulding along z. st: [z, bottom, top, half width at the bottom, half width at the top, corner radius] from one end to the other
func hull(st: Array, mat: Variant, xf := Transform3D.IDENTITY, n_ := 2, rim := 0.004) -> void:
	var rings := []
	for i in st.size():
		var a: Array = st[i]; var o := soft(PackedVector2Array([Vector2(-a[3], a[1]), Vector2(a[3], a[1]), Vector2(a[4], a[2]), Vector2(-a[4], a[2])]), a[5], n_); var last := i == 0 or i == st.size() - 1; var r := PackedVector3Array(); var small := inset(o, minf(rim, a[5] * 0.8)) if last else o; var z: float = a[0]; var dz: float = rim * signf(st[-1][0] - st[0][0]) * (1.0 if i == 0 else -1.0)
		if last:
			for p in small: r.append(xf * Vector3(p.x, p.y, z))
		var w := PackedVector3Array()
		for p in o: w.append(xf * Vector3(p.x, p.y, z + (dz if last else 0.0)))
		if i == 0: rings.append(r); rings.append(w)
		elif last: rings.append(w); rings.append(r)
		else: rings.append(w)
	skin(rings, mat)
## round bar along a path
func tube(path: Array, r: float, mat: int, seg := 7) -> void:
	var rings := []; var up := Vector3.UP
	for i in path.size():
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized(); if absf(d.dot(up)) > 0.95: up = Vector3.RIGHT
		var x := d.cross(up).normalized(); var y := x.cross(d); up = y; var o := PackedVector3Array()
		for k in seg: o.append(path[i] + (x * cos(TAU * k / seg) + y * sin(TAU * k / seg)) * r)
		rings.append(o)
	skin(rings, mat)
## coin standing on xf, y is its axis
func disc(xf: Transform3D, r: float, h: float, mat: int, seg := 14, bevel := 0.002, top := -1) -> void: plate(circle(r, seg), xf, h, bevel, mat, false, top)

static func circle(r: float, seg: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for k in seg: o.append(Vector2.from_angle(TAU * k / seg) * r)
	return o
## the outline moved inwards by d
static func inset(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var o := PackedVector2Array(); var K := p.size(); var sg := 1.0 if not Geometry2D.is_polygon_clockwise(p) else -1.0
	for i in K:
		var a := (p[i] - p[(i + K - 1) % K]).normalized().orthogonal() * -sg; var b := (p[(i + 1) % K] - p[i]).normalized().orthogonal() * -sg; o.append(p[i] + (a + b) / maxf(0.4, 1.0 + a.dot(b)) * d)
	return o
## corners rounded with n steps. r: one radius, or one for each corner
static func soft(p: PackedVector2Array, r: Variant, n_ := 3) -> PackedVector2Array:
	var o := PackedVector2Array(); var K := p.size()
	for i in K:
		var c := p[i]; var a := p[(i + K - 1) % K] - c; var b := p[(i + 1) % K] - c; var q: float = r if r is float else r[i]; if q <= 0.0: o.append(c); continue
		var s := c + a.normalized() * minf(q, a.length() * 0.49); var e := c + b.normalized() * minf(q, b.length() * 0.49)
		for k in n_ + 1: var t := k / float(n_); o.append(s.lerp(c, t).lerp(c.lerp(e, t), t))
	return o
func mesh() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
