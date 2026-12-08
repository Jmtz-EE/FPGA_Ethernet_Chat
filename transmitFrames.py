from scapy.all import Ether, Raw, get_if_hwaddr, hexdump, sendp, show_interfaces

show_interfaces()
iface = "Surface Ethernet Adapter"  

frame = Ether(
    dst="ff:ff:ff:ff:ff:ff",
    src=get_if_hwaddr(iface),
    type=0x88B5,
) / Raw(bytes(range(46)))

hexdump(frame)
sendp(frame, iface=iface, count=1)