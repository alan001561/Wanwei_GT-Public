import ctypes as c
from ctypes import c_void_p as ptr,c_uint32 as u32,byref
from prepare import mem,check

def devices():
    check(min(mem())>=1100,'内存低，暂不读取硬件信息。')
    lib=c.WinDLL('vulkan-1.dll')
    class CI(c.Structure):
        _fields_=[('typ',u32),('next',ptr),('flags',u32),('app',ptr),('lc',u32),('layers',ptr),('ec',u32),('ext',ptr)]
    instance=ptr(); ci=CI();ci.typ=1
    check(lib.vkCreateInstance(byref(ci),None,byref(instance))==0,'Vulkan not available')
    n=u32();lib.vkEnumeratePhysicalDevices(instance,byref(n),None)
    gpu=(ptr*n.value)();lib.vkEnumeratePhysicalDevices(instance,byref(n),gpu)
    result=[]
    for i,x in enumerate(gpu):
        props=c.create_string_buffer(2048)
        lib.vkGetPhysicalDeviceProperties(ptr(x),byref(props))
        name=bytes(props[20:276]).split(b'\0')[0].decode('utf-8','replace')
        vendor=int.from_bytes(props[8:12],'little');kind=int.from_bytes(props[16:20],'little')
        print('Local Vulkan device',i,name,hex(vendor),kind)
        result.append((i,name,vendor,kind))
    lib.vkDestroyInstance(instance,None)
    return result
if __name__=='__main__':devices()