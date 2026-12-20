package main

import (
	"context"
	"log"
	"net/http"
	"os"

	"github.com/gin-gonic/gin"
	"github.com/minio/minio-go/v7"
	"github.com/minio/minio-go/v7/pkg/credentials"
)

const bucket = "reports"

func main() {
	user := os.Getenv("MINIO_ROOT_USER")
	password := os.Getenv("MINIO_ROOT_PASSWORD")
	client, err := minio.New("minio:9000", &minio.Options{
		Creds: credentials.NewStaticV4(user, password, ""),
	})
	if err != nil {
		log.Fatal(err)
	}
	ctx := context.Background()
	exists, err := client.BucketExists(ctx, bucket)
	if err != nil {
		log.Fatal(err)
	}
	if !exists {
		err = client.MakeBucket(ctx, bucket, minio.MakeBucketOptions{})
		if err != nil {
			log.Fatal(err)
		}
	}
	r := gin.Default()
	r.POST("/files/:filename", func(c *gin.Context) {
		req := c.Request
		name := c.Param("filename")
		_, err := client.PutObject(req.Context(), bucket, name, req.Body, req.ContentLength, minio.PutObjectOptions{})
		if err != nil {
			c.String(http.StatusInternalServerError, "Ошибка записи в MinIO")
			return
		}
		c.String(http.StatusCreated, "Загружен %s\n", name)
	})
	r.GET("/files/:filename", func(c *gin.Context) {
		name := c.Param("filename")
		obj, err := client.GetObject(c.Request.Context(), bucket, name, minio.GetObjectOptions{})
		if err != nil {
			c.String(http.StatusInternalServerError, "Ошибка чтения из MinIO")
			return
		}
		defer obj.Close()

		info, err := obj.Stat()
		if err != nil {
			if minio.ToErrorResponse(err).Code == "NoSuchKey" {
				c.String(http.StatusNotFound, "Файл не найден")
			} else {
				c.String(http.StatusInternalServerError, "Ошибка чтения из MinIO")
			}
			return
		}
		c.DataFromReader(http.StatusOK, info.Size, "application/octet-stream", obj, nil)
	})
	log.Fatal(r.Run(":8080"))
}
