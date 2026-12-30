import json
r=lambda f:open(f,encoding='utf-8').read()
names=['Hallo Welt','Lauflicht','Schalter auf LEDs','Primzahlen','Interrupt-Zähler']
j=lambda v:json.dumps(v).replace('</','<\\/')
h=r('ui.html').replace('/*CORE*/',r('core.js')+r('machine.js')).replace('/*MONITOR*/',j(r('monitor.asm'))).replace('/*EXAMPLES*/',j([[n,r(f'ex/{i+1}.asm')] for i,n in enumerate(names)]))
bn=['Zahlenraten','Primzahlen','Lauflicht','Mandelbrot']
h=h.replace('/*BASIC*/',j(r('basic.asm'))).replace('/*BEXAMPLES*/',j([[n,r(f'bas/{i+1}.bas')] for i,n in enumerate(bn)]))
open('mini68.html','w',encoding='utf-8').write(h)
