//go:build windows

// RR Studio Pro launcher: sets up the program's folders and starts the studio
// without a console window. Built by scripts/package-windows.sh.
package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
	"unsafe"
)

var lib = "ardour9" // set at build time: -ldflags "-X main.lib=..."

func main() {
	self, err := os.Executable()
	if err != nil {
		fail(err.Error())
	}
	root := filepath.Dir(self)
	bin, l := filepath.Join(root, "bin"), filepath.Join(root, "lib", lib)
	exe := filepath.Join(bin, lib+".exe")
	if _, err := os.Stat(exe); err != nil {
		fail("RR Studio Pro is incomplete (" + exe + " is missing). Please reinstall it.")
	}
	env := os.Environ()
	set := func(k, v string) {
		for i, e := range env {
			if strings.HasPrefix(strings.ToUpper(e), strings.ToUpper(k)+"=") {
				env[i] = k + "=" + v
				return
			}
		}
		env = append(env, k+"="+v)
	}
	// On Windows the studio finds share\, etc\ and lib\<lib>\ (engine, surfaces, panners) from its
	// own install folder. ARDOUR_DLL_PATH is read as ONE folder, so it must not be a list.
	set("PATH", bin+";"+l+";"+os.Getenv("PATH"))
	set("ARDOUR_DLL_PATH", l)
	set("ARDOUR_DATA_PATH", filepath.Join(root, "share", lib))
	set("ARDOUR_CONFIG_PATH", filepath.Join(root, "etc", lib))
	set("ARDOUR_BACKEND_PATH", filepath.Join(l, "backends"))
	set("VAMP_PATH", filepath.Join(root, "lib", "vamp"))
	set("LV2_PATH", filepath.Join(root, "lib", "lv2")+";"+os.Getenv("LV2_PATH"))
	cmd := exec.Command(exe, os.Args[1:]...)
	cmd.Env, cmd.Dir = env, root
	if err := cmd.Start(); err != nil {
		fail("Could not start RR Studio Pro: " + err.Error())
	}
}

func fail(msg string) {
	t, _ := syscall.UTF16PtrFromString("RR Studio Pro")
	m, _ := syscall.UTF16PtrFromString(msg)
	syscall.NewLazyDLL("user32.dll").NewProc("MessageBoxW").Call(0, uintptr(unsafe.Pointer(m)), uintptr(unsafe.Pointer(t)), 0x10)
	os.Exit(1)
}
