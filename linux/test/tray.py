#!/usr/bin/env python3
"""A stand-in for a desktop panel's tray, for linux/test/tray.sh.

tray.py watch            own org.kde.StatusNotifierWatcher and record the items that register
tray.py list             print the labels of the tray item's menu
tray.py click <WORD>...  click the first menu item whose label holds every WORD
"""
import sys, time
from gi.repository import Gio, GLib

STATE = "/tmp/tray-items"
XML = """<node><interface name="org.kde.StatusNotifierWatcher">
<method name="RegisterStatusNotifierItem"><arg type="s" direction="in"/></method>
<method name="RegisterStatusNotifierHost"><arg type="s" direction="in"/></method>
<property name="RegisteredStatusNotifierItems" type="as" access="read"/>
<property name="IsStatusNotifierHostRegistered" type="b" access="read"/>
<property name="ProtocolVersion" type="i" access="read"/>
<signal name="StatusNotifierItemRegistered"><arg type="s"/></signal>
</interface></node>"""


def watch():
    items = []

    def call(conn, sender, path, iface, method, params, inv):
        if method == "RegisterStatusNotifierItem":
            name = params.unpack()[0]
            items.append(name)
            with open(STATE, "a") as f:
                f.write(f"{sender} {name}\n")
        inv.return_value(None)

    def prop(conn, sender, path, iface, name):
        return {"RegisteredStatusNotifierItems": GLib.Variant("as", items),
                "IsStatusNotifierHostRegistered": GLib.Variant("b", True),
                "ProtocolVersion": GLib.Variant("i", 0)}[name]

    def acquired(conn, name):
        conn.register_object("/StatusNotifierWatcher", Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0],
                             call, prop, None)

    Gio.bus_own_name(Gio.BusType.SESSION, "org.kde.StatusNotifierWatcher", 0, acquired, None, None)
    GLib.MainLoop().run()


def menu():
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    for _ in range(30):
        try:
            sender, name = open(STATE).read().split("\n")[-2].split()
            break
        except (OSError, IndexError, ValueError):
            time.sleep(1)
    else:
        sys.exit("no tray item registered")
    service = sender if name.startswith("/") else name
    path = name if name.startswith("/") else "/StatusNotifierItem"
    item = Gio.DBusProxy.new_sync(bus, 0, None, service, path, "org.kde.StatusNotifierItem", None)
    mpath = item.get_cached_property("Menu").unpack()
    m = Gio.DBusProxy.new_sync(bus, 0, None, service, mpath, "com.canonical.dbusmenu", None)
    return m


def labels(m):
    out = []

    def walk(node):
        nid, props, children = node
        out.append((nid, props.get("label", "") if props.get("visible", True) else ""))
        if "-v" in sys.argv:
            print(" ", nid, props, file=sys.stderr)
        for c in children:
            walk(c)

    for _ in range(2):  # fcitx5 fills a submenu when it is about to show
        m.call_sync("AboutToShow", GLib.Variant("(i)", (0,)), 0, -1, None)
        _, layout = m.call_sync("GetLayout", GLib.Variant("(iias)", (0, -1, [])), 0, -1, None).unpack()
        out.clear()
        walk(layout)
        for nid, _ in list(out):
            m.call_sync("AboutToShow", GLib.Variant("(i)", (nid,)), 0, -1, None)
    return out


def main():
    cmd = sys.argv[1]
    if cmd == "watch":
        return watch()
    m = menu()
    # Rime's submenu shows once its session exists, which waits for the deployment after fcitx5 starts
    for _ in range(60):
        items = labels(m)
        if any(label == "Deploy" for _, label in items):
            break
        time.sleep(2)
    if cmd == "list":
        for _, label in items:
            if label:
                print(" ", label)
    elif cmd == "click":
        words = sys.argv[2:]
        for nid, label in items:
            if label and all(w in label for w in words):
                m.call_sync("Event", GLib.Variant("(isvu)", (nid, "clicked", GLib.Variant("i", 0), 0)), 0, -1, None)
                print("clicked:", label)
                return
        sys.exit("no menu item with " + " ".join(words))


main()
