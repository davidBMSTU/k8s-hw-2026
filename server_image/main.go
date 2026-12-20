package main

import (
	"context"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"path"
	"time"

	"github.com/minio/minio-go/v7"
	"github.com/minio/minio-go/v7/pkg/credentials"
)

/* Хелпер, чтобы вернуть значение из переменной оркужения, либо дефолт */
func env(key, def string) string {
	if val := os.Getenv(key); val != "" {
		return val
	}

	return def
}

func main() {
	endpoint := env("MINIO_ENDPOINT", "minio:9000") /* адрес MinIO */
	bucket := env("MINIO_BUCKET", "photos")         /* имя бакета */

	/* создаёт S3-клиент, указывающий на endpoint */
	client_minio, err := minio.New(endpoint, &minio.Options{
		Creds: credentials.NewStaticV4(
			env("MINIO_ACCESS_KEY", "minioadmin"),
			env("MINIO_SECRET_KEY", "minioadmin"), ""),
	})

	if err != nil {
		log.Fatal(err)
	}

	/* Retry-цикл, если Minio готов не сразу */
	/* цикл бесконечный */
	ctext := context.Background()
	for {
		exists, err := client_minio.BucketExists(ctext, bucket)

		if err == nil {
			if !exists {
				err = client_minio.MakeBucket(ctext, bucket, minio.MakeBucketOptions{})
			}

			if err == nil {
				break
			}
		}

		log.Printf("waiting for MinIO: %v", err)
		time.Sleep(2 * time.Second)
	}

	mux := http.NewServeMux() /* создаём HTTP-роутер */

	/* Маршрут POST /photos */
	/* загрузка файла в photos */
	mux.HandleFunc("POST /photos", func(w http.ResponseWriter, r *http.Request) {
		file, header, err := r.FormFile("file")
		if err != nil {
			http.Error(w, "missing form field 'file'", http.StatusBadRequest)

			return
		}

		defer file.Close()

		base := path.Base(header.Filename)
		_, err = client_minio.PutObject(r.Context(), bucket, base, file, header.Size,
			minio.PutObjectOptions{ContentType: header.Header.Get("Content-Type")})

		if err != nil {
			log.Printf("put %s: %v", base, err)
			http.Error(w, "failed to store file", http.StatusInternalServerError)

			return
		}

		w.WriteHeader(http.StatusCreated)
		fmt.Fprintf(w, "stored %s\n", base)
	})

	/* Маршрут GET /photos */
	/* скачивание файла из photos */
	mux.HandleFunc("GET /photos/{name}", func(w http.ResponseWriter, r *http.Request) {
		name := r.PathValue("name")
		obj, err := client_minio.GetObject(r.Context(), bucket, name, minio.GetObjectOptions{})
		if err != nil {
			http.Error(w, "read error", http.StatusInternalServerError)

			return
		}

		defer obj.Close()

		info, err := obj.Stat()
		if err != nil {
			if minio.ToErrorResponse(err).Code == "NoSuchKey" {
				http.NotFound(w, r)

				return
			}

			http.Error(w, "read error", http.StatusInternalServerError)
			return
		}

		w.Header().Set("Content-Type", info.ContentType)
		io.Copy(w, obj)
	})

	log.Println("listening on :8080")
	log.Fatal(http.ListenAndServe(":8080", mux))
}
