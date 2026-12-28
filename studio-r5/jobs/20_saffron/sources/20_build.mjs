import {fileURLToPath} from 'node:url';
import {makeCity} from './20_city.mjs';
import {tunnels} from './20_paths.mjs';
import {city,dump} from './20_form.mjs';
makeCity();
tunnels();
const metres=Object.values(city.routes).reduce((a,b)=>a+b.length,0);
console.log('外廊中线建模长度（米，实走另验）',metres.toFixed(2));
dump(fileURLToPath(new URL('../project/districts/glass_deep/20_saffron/',import.meta.url)));
