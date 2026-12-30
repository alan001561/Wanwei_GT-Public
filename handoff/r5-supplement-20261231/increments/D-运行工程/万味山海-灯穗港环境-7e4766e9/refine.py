from compare import select,lock
from prepare import ROOT
import runpy
with lock():
    select('before')
    m=ROOT/'make_edit.py'
    s=m.read_text('utf-8').replace('float posts = length(vec2(clamp(round((plan.x+95.2)/4.75),0.,2.)*4.75-(plan.x+95.2),abeam-6.15));','float post_x = min(abs(plan.x+95.2),min(abs(plan.x+90.6),abs(plan.x+85.5)));\n\t\t\t\tfloat posts = length(vec2(post_x,abeam-6.15));').replace('float rim = 1.-smoothstep(.17,2.60,sea+1.31*(wash-.5)+.35*(fleck-.5));','float rim = (1.-smoothstep(.17,2.60,sea+1.31*(wash-.5)+.35*(fleck-.5)))*(1.-smoothstep(-68.,-64.,p.x));').replace('.28*sin(PI*t)','-.035*sin(PI*t)')
    m.write_text(s,'utf-8',newline='\n')
    runpy.run_path(str(m))
    select('after')