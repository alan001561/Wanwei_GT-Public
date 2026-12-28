"""用随 Blender 提供的 Python 与 NumPy 重建全部可编辑母件和运行存储。"""
from stone26 import *
import delta26, pottery26, arcade26, lanes26, gorge26, memory26, landmarks26

def build():
    a=Atelier()
    pottery26.build(a)
    delta26.district(a)
    arcade26.build(a)
    lanes26.build(a)
    gorge26.build(a)
    memory26.build(a)
    landmarks26.build(a)
    return a

if __name__=='__main__':
    a=build()
    a.pack()
    for route in a.layout['paths']:
        print(route['id'],route['name'],len(route['points']),round(lanes26.distance_table(route['points'])[-1],1))
