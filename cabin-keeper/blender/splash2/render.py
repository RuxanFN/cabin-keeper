"""blender -b kc_splash.blend -P render.py -- <out dir> <percent> <samples> [first last [step]]"""
import bpy, sys
a = sys.argv[sys.argv.index('--') + 1:]; s = bpy.context.scene; s.render.filepath = a[0] + '/f'; s.render.resolution_percentage = int(a[1]); s.cycles.samples = int(a[2]);
if len(a) > 4: s.frame_start, s.frame_end = int(a[3]), int(a[4])
if len(a) > 5: s.frame_step = int(a[5])
pf = bpy.context.preferences.addons['cycles'].preferences; pf.compute_device_type = 'OPTIX'; pf.get_devices()
for d in pf.devices: d.use = d.type == 'OPTIX'
s.cycles.device = 'GPU'; s.cycles.denoising_use_gpu = True; s.render.compositor_device = 'GPU'; s.render.use_persistent_data = True; bpy.ops.render.render(animation=True); print('ALLDONE')
