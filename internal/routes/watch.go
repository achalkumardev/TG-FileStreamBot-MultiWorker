package routes

import (
	"fmt"
	"net/http"

	"github.com/gin-gonic/gin"
)

const edgePlayerHost = "https://tg-stream-edge.stream-bot.workers.dev"

func (e *allRoutes) LoadWatch(r *Route) {
	r.Engine.GET("/watch/:messageID", getWatchRoute)
	r.Engine.HEAD("/watch/:messageID", getWatchRoute)
}

func getWatchRoute(ctx *gin.Context) {
	messageID := ctx.Param("messageID")
	targetURL := fmt.Sprintf("%s/watch/%s", edgePlayerHost, messageID)
	if ctx.Request.URL.RawQuery != "" {
		targetURL = fmt.Sprintf("%s?%s", targetURL, ctx.Request.URL.RawQuery)
	}
	ctx.Redirect(http.StatusTemporaryRedirect, targetURL)
}
