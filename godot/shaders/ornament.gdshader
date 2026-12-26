shader_type spatial;
// The tree's ornaments (xmas_tree.gd): each hangs on its own, so each is one surface, its glass, tin, paint and gingerbread by vertex colour.
// UV2 is how rough and how metal; they glow a little of their own colour, as InnDress._tree_glow has it.
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = UV2.x;
	METALLIC = UV2.y;
	EMISSION = COLOR.rgb * 0.18;
}
