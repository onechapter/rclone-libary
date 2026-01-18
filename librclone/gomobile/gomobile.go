// Package gomobile exports shims for gomobile use
package gomobile

import (
	"encoding/json"
	"fmt"
	"strings"

	"github.com/rclone/rclone/librclone/librclone"
	mobilepkg "github.com/rclone/rclone/mobile"

	_ "github.com/rclone/rclone/backend/all" // import all backends
	_ "github.com/rclone/rclone/cmd/all"      // import all commands (including bisync)
	_ "github.com/rclone/rclone/lib/plugin"   // import plugins

	_ "golang.org/x/mobile/event/key" // make go.mod add this as a dependency
)

// RcloneInitialize initializes rclone as a library
func RcloneInitialize() {
	librclone.Initialize()
}

// RcloneFinalize finalizes the library
func RcloneFinalize() {
	librclone.Finalize()
}

// RcloneRPCResult is returned from RcloneRPC
//
//	Output will be returned as a serialized JSON object
//	Status is a HTTP status return (200=OK anything else fail)
type RcloneRPCResult struct {
	Output string
	Status int
}

// RcloneRPC has an interface optimised for gomobile, in particular
// the function signature is valid under gobind rules.
//
// https://pkg.go.dev/golang.org/x/mobile/cmd/gobind#hdr-Type_restrictions
func RcloneRPC(method string, input string) (result *RcloneRPCResult) { //nolint:deadcode
	output, status := librclone.RPC(method, input)
	return &RcloneRPCResult{
		Output: output,
		Status: status,
	}
}

// Rclone exposes a limited CLI subset implemented in the mobile package.
// argsJSON must be a JSON array of strings, e.g.
//
//	["--config","/path/to/rclone.conf","config","dump"]
//
// Passing an empty string will execute without arguments.
func Rclone(argsJSON string) string { //nolint:deadcode
	argsJSON = strings.TrimSpace(argsJSON)
	if argsJSON == "" {
		return mobilepkg.Rclone()
	}

	var args []string
	if err := json.Unmarshal([]byte(argsJSON), &args); err != nil {
		return fmt.Sprintf(`{"error":"invalid args JSON: %s"}`, escapeJSON(err.Error()))
	}
	return mobilepkg.Rclone(args...)
}

func escapeJSON(input string) string {
	replacer := strings.NewReplacer(`\`, `\\`, `"`, `\"`)
	return replacer.Replace(input)
}
