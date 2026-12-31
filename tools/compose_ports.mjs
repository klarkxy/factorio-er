// ImageMagick 7, Node 18+. Invoked by build_sprites.py from the repository root.
// A port tuple is [edge clockwise from north, lateral offset in tiles, kind].
// Positive offsets run clockwise along that edge. Only the fittings rotate.
import { existsSync, readFileSync } from 'node:fs'
import { execFileSync } from 'node:child_process'

const shaft = [[1, 0], [3, 0]]
const cross = [...shaft, [0, 0], [2, 0]]
const aperture = kind => cross.map(([side]) => [side, 0, kind])
const ports = {
  'shaft-corner': [[0, 0], [1, 0]],
  'mechanical-assembler': shaft, 'mechanical-drill': shaft,
  'electric-motor': shaft, generator: shaft, flywheel: shaft,
  'steam-engine': [...shaft, [0, 0, 'steam'], [2, 0, 'steam']],
  'rolling-mill': [...shaft, [0, 0, 'hot']],
  waterwheel: [...shaft, [2, 0], [0, 0, 'shore']],
  clutch: cross,
  'power-splitter': [...cross, [0, 0, 'priority']],
  'air-duct': [[0, 0, 'air']],
  blower: [1, 2, 3].flatMap(side => [[side, -.5], [side, .5]]),
  'electric-fan': [],
  'heat-boiler': [[3, -.5, 'water'], [1, .5, 'water'], [0, 0, 'steam'], [2, 0, 'hot']],
  'heat-exchanger': [[3, 1, 'hot-in'], [1, -1, 'hot-out'], [1, 1, 'cold-in'], [3, -1, 'cold-out']],
  'laser-emitter': [[0, 0, 'laser']],
  'beam-splitter': aperture('glass'),
  'beam-combiner': [...aperture('glass'), [0, 0, 'laser']],
  'particle-injector': [[0, 0, 'beam']],
  'beam-extractor': [...aperture('coil'), [0, 0, 'beam']],
  'bending-magnet': [...aperture('coil'), [0, 0, 'beam']],
}
for (const id of ['blower', 'electric-fan']) ports[id].push([0, -.5, 'air'], [0, .5, 'air'])

const colors = {
  shaft: '#cc974c', priority: '#99ff60', glass: '#00ceee', laser: '#57fff7',
  shore: '#61caff', water: '#3faff4', steam: '#e6efff', hot: '#ff773d', cold: '#48c9ff',
  coil: '#a275ec', beam: '#ed96ff', air: '#b5efff'
}
function fitting(side, offset, kind, w, h, behind) {
  const [material, flow] = kind.split('-')
  const accent = colors[material]
  const depth = Math.min(w,h) === 64 ? .63 : 1
  const radius = (side % 2 ? w : h) / 2
  // The flange bridges the space between the body and the edge of its tile.
  const nozzle = `fill '#231c1b' rectangle -10,1 10,25
    fill '#7a7170' rectangle -8,2 8,24 fill '#ded5bf' rectangle -6,2 -3,22
    fill '#443c36' rectangle 4,2 7,24
    fill '#251f1d' rectangle -13,7 13,17 fill '#958675' rectangle -11,9 11,15
    fill '${accent}' rectangle -9,10 9,13 fill '#fff2ca' rectangle -8,9 -4,12`
  const arrow = `push graphic-context translate 0,12 rotate ${flow === 'in' ? 180 : 0}
    stroke '#121414' stroke-width 4 fill '${accent}' polygon 0,-10 12,6 0,2 -12,6
    stroke none polygon 0,-10 12,6 0,2 -12,6 pop graphic-context`
  const mark = ['priority','laser','beam','air','shore'].includes(kind)
  const length = radius/depth
  const bridge = `fill '#231d1b' rectangle -9,6 9,${length}
    fill '#645852' rectangle -7,6 7,${length} fill '#b59b79' rectangle -5,6 -3,${length}
    fill '#96806c' rectangle 1,6 3,${length}`
  const face = (mark ? '' : nozzle) + ' ' + (mark || flow ? arrow : '')
  return `push graphic-context translate ${(w-1)/2},${(h-1)/2} rotate ${side*90}
    translate ${offset*64},${-radius+1} scale ${depth},${depth}
    ${behind ? bridge : face} pop graphic-context`
}

const entityDir = 'mod/graphics/entity'
const png = (file, ...args) => execFileSync('magick', [...args, '-strip', '-depth', '8', 'PNG32:'+file])
const specs = JSON.parse(readFileSync(0, 'utf8'))
const aerospaceStatic = new Set([
  'er-rocket-assembly-bay',
  'er-propellant-umbilical',
  'er-launch-control-station',
])
for (const [id, spec] of Object.entries(specs)) {
  if (spec.domain === 'control' || aerospaceStatic.has(id)) continue
  const key = id.slice(3)
  const base = entityDir+'/'+id
  const source = 'tools/art/bodies/'+id+'.png'
  const custom = existsSync(source)
  const body = custom ? source : base+'.png'
  const layout = ports[key]
  if (!layout && !spec.directions) continue
  const variants = spec.directions || {base:spec}
  for (const [dir, {width:w,height:h}] of Object.entries(variants)) {
    const turn = dir === 'base' ? 0 : 'nesw'.indexOf(dir)
    const file = dir === 'base' ? base : base+'-'+dir
    if (layout) {
      const args = [body]
      if (key === 'shaft-corner') args.push('-crop','34x36+14+19','+repage')
      const fittings = behind => layout.map(([side,offset,kind='shaft']) =>
        fitting((side+turn)%4, offset, kind, w, h, behind)).join('\n')
      const gap = key === 'shaft-corner' ? 23 : Math.min(w,h) === 64 ? 16 : 29
      png(file+'.png', '-size',w+'x'+h,'xc:none','-draw',fittings(true),
        '(', ...args, '-trim','+repage','-resize',(w-gap)+'x'+(h-gap), ')',
        '-gravity','Center','-composite','-gravity','NorthWest','-draw',fittings(false))
    } else {
      // Planar shaft pieces and mirrors have no upright housing.
      const flip = key === 'optical-mirror' ? '-flop' : '-transpose'
      png(file+'.png', body, ...(turn % 2 ? [flip] : []))
    }
    png(file+'-shadow.png',file+'.png','-fill','black','-colorize','100%',
      '-resize','88%x65%!','-channel','A','-blur','0x1','+channel','-background','none',
      '-gravity','Center','-extent',w+'x'+h+'-'+Math.round(w*.05)+'-'+Math.round(h*.14))
    if (custom && turn === 0) {
      png('mod/graphics/icons/'+id+'.png',body,'-trim','+repage','-resize','58x58',
        '-gravity','Center','-background','none','-extent','64x64')
      if (spec.directions) {
        png(base+'.png',file+'.png')
        png(base+'-shadow.png',file+'-shadow.png')
      }
    }
  }
}
