package main

import (
	"context"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/minio/minio-go/v7"
	"github.com/minio/minio-go/v7/pkg/credentials"
)

const bucket = "test"

func NewMinioClient() (*minio.Client, error) {
	endpoint := os.Getenv("MINIO_ENDPOINT")
	endpoint = strings.TrimPrefix(endpoint, "http://")
	return minio.New(endpoint, &minio.Options{
		Creds:  credentials.NewStaticV4(os.Getenv("MINIO_ACCESS_KEY"), os.Getenv("MINIO_SECRET_KEY"), ""),
		Secure: false,
	})
}

func CreateBucket(ctx context.Context, client *minio.Client) error {
	exists, err := client.BucketExists(ctx, bucket)
	if err != nil {
		return err
	}
	if !exists {
		for {
			if err := CreateBucket(ctx, client); err == nil {
				break
			}
			time.Sleep(2 * time.Second)
		}
	}
	return nil
}

func UploadFile(client *minio.Client) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			http.Error(w, "SOSIIIII", http.StatusMethodNotAllowed)
			return
		}

		filename := strings.TrimPrefix(r.URL.Path, "/")

		if filename == "" {
			http.Error(w, "empty filename is not available", http.StatusBadRequest)
			return
		}

		info, err := client.PutObject(r.Context(), bucket, filename, r.Body, r.ContentLength, minio.PutObjectOptions{ContentType: r.Header.Get("Content-type")})
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}

		log.Printf("uploaded file %s", info.Key)
		w.WriteHeader(http.StatusCreated)
	}
}

func DownloadFile(client *minio.Client) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet {
			http.Error(w, "method is not allowed!", http.StatusMethodNotAllowed)
			return
		}

		filename := strings.TrimPrefix(r.URL.Path, "/")
		if filename == "" {
			http.Error(w, "empty filename", http.StatusBadRequest)
		}

		obj, err := client.GetObject(r.Context(), bucket, filename, minio.GetObjectOptions{})
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		defer obj.Close()

		stat, err := obj.Stat()
		if err != nil {
			errResp := minio.ToErrorResponse(err)
			if errResp.Code == "NoSuchKey" {
				http.Error(w, "file not found", http.StatusNotFound)
				return
			}
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}

		w.Header().Set("Content-Type", stat.ContentType)
		w.Header().Set("Content-Length", fmt.Sprintf("%d", stat.Size))
		if _, err := io.Copy(w, obj); err != nil {
			log.Printf("copy error: %v", err)
		}
	}
}

func main() {
	client, err := NewMinioClient()
	if err != nil {
		log.Fatal(err)
	}

	if err := CreateBucket(context.Background(), client); err != nil {
		log.Fatal(err)
	}

	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		switch r.Method {
		case http.MethodPost:
			UploadFile(client)(w, r)
		case http.MethodGet:
			DownloadFile(client)(w, r)
		default:
			http.Error(w, "method not allowed!!", http.StatusMethodNotAllowed)
		}
	})
	http.ListenAndServe(":7272", nil)
}
