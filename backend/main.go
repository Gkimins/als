package main

import (
	"flag"
	"fmt"

	"github.com/samlm0/als/v2/als"
	"github.com/samlm0/als/v2/config"
	"github.com/samlm0/als/v2/fakeshell"
)

// version is set at build time with -ldflags "-X main.version=<tag>".
var version = "dev"

var shell = flag.Bool("shell", false, "Start as fake shell")
var showVersion = flag.Bool("version", false, "Print the version and exit")

func main() {
	flag.Parse()
	if *showVersion {
		fmt.Println("als " + version)
		return
	}

	if *shell {
		config.IsInternalCall = true
		config.Load()
		fakeshell.HandleConsole()
		return
	}

	config.LoadWebConfig()

	als.Init()
}
