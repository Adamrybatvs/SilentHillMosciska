# Mościska

## First run on a new computer

Build the village before playing. Git excludes `godot/scene/street.glb` (about 1 GB).
Without it the title screen still works, but the street, buildings, collisions
and navigation are missing.

With Blender 5.3 installed, run these commands in PowerShell from the repository
root. The export goes into `out` so the tracked textures and scene metadata stay
unchanged.

```powershell
$blender = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
& $blender -b --factory-startup --python-exit-code 1 -P build_house.py -- out --no-render
if ($LASTEXITCODE -ne 0) { throw 'Village build failed' }
& $blender -b out/mosciska.blend --python-exit-code 1 -P export_godot.py -- out/export
if ($LASTEXITCODE -ne 0) { throw 'Godot export failed' }
Copy-Item out/export/scene/street.glb godot/scene/
```

Open `godot/project.godot` in Godot 4.8, wait for the import to finish, then
press F5 and choose **Nowa gra**. The output should show
`Spider navigation:` with a positive polygon count and `ready`.

See [MOSCISKA.md](MOSCISKA.md) for camera locations, scene generation and tests.
