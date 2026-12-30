from pathlib import Path
p=Path(__file__).parent/'rope_probe.gd';s=p.read_text('utf-8')
s=s.replace('game._apply_sky(4 if label=="rain" else 0)','game.process_mode=Node.PROCESS_MODE_INHERIT\n\t\tgame._apply_sky(4 if label=="rain" else 0)')
s=s.replace('var sky=game.get_world_3d().environment','''for i in 42:await RenderingServer.frame_post_draw
		game.process_mode=Node.PROCESS_MODE_DISABLED
		var sky=game.get_world_3d().environment
		var sunlight:float=game.get_node("Sun").light_energy
		var rain_amount:=1. if label=="rain" else 0.
		mat.set_shader_parameter("rain",rain_amount)''')
s=s.replace('for _f in range(15):await RenderingServer.frame_post_draw','''for _f in range(6):
				game.get_node("Sun").light_energy=sunlight
				mat.set_shader_parameter("rain",rain_amount)
				await RenderingServer.frame_post_draw''')
p.write_text(s,'utf-8',newline='\n')