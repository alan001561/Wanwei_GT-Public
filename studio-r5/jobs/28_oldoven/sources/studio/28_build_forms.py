"""在本机 Blender 随附的 Python 3.11 下运行。只写入本组。"""
from oven_form import finish
from oven_food import create_food
from oven_kit import create_kit
from oven_village import create_village

if __name__=='__main__':
    create_kit()
    create_food()
    create_village()
    finish()
