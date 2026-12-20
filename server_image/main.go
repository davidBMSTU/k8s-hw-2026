package main

import (
	"net/http"
	"file-server/controllers"
	"file-server/storage"
	"github.com/minio/minio-go/v7"
	"github.com/minio/minio-go/v7/pkg/credentials"
	"log"
	"os"
)



func main() {
	
	opts := &minio.Options{
		Creds: credentials.NewStaticV4(
			os.Getenv("MINIO_USER"),
			os.Getenv("MINIO_PASSWORD"),
			"",
		),
		Secure: false,
	}

	store, err := storage.NewMinioStorage(os.Getenv("MINIO_ENDPOINT"), opts)

	if err != nil{
		log.Fatal(err)
		return
	}

	handler := controllers.NewHandler(store)
	mux := http.NewServeMux()
	handler.RegisterRoutes(mux)

	if err := http.ListenAndServe(":8080", mux); err != nil {
    	log.Fatal(err)
	}


}