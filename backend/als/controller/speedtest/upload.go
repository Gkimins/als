package speedtest

import (
	"errors"
	"io"
	"net/http"
	"time"

	"github.com/gin-gonic/gin"
	"github.com/samlm0/als/v2/als/client"
)

// Sizes accepted by the fixed-size upload test.
var uploadTestSizes = []string{"100MB"}

// HandleUploadTest receives exactly :size bytes, discards them and reports
// how long the server spent receiving the body.
func HandleUploadTest(c *gin.Context) {
	sizeName := c.Param("size")
	if !contains(uploadTestSizes, sizeName) {
		c.JSON(404, &gin.H{"success": false, "error": "Invalid upload size"})
		return
	}

	size, err := sizeToBytes(sizeName)
	if err != nil {
		c.JSON(400, &gin.H{"success": false, "error": "Invalid upload size"})
		return
	}

	if c.Request.ContentLength > size {
		c.JSON(http.StatusRequestEntityTooLarge, &gin.H{"success": false, "error": "Upload too large"})
		return
	}

	client.WaitQueue(c.Request.Context(), nil)

	body := http.MaxBytesReader(c.Writer, c.Request.Body, size)
	defer body.Close()

	start := time.Now()
	received, err := io.Copy(io.Discard, body)
	duration := time.Since(start)

	if err != nil {
		var maxErr *http.MaxBytesError
		if errors.As(err, &maxErr) {
			c.JSON(http.StatusRequestEntityTooLarge, &gin.H{"success": false, "error": "Upload too large"})
			return
		}
		c.JSON(400, &gin.H{"success": false, "error": "Upload interrupted"})
		return
	}

	if received != size {
		c.JSON(400, &gin.H{"success": false, "error": "Incomplete upload", "bytes": received})
		return
	}

	c.Header("Cache-Control", "no-store")
	c.JSON(200, &gin.H{
		"success":     true,
		"bytes":       received,
		"duration_ms": duration.Milliseconds(),
	})
}
