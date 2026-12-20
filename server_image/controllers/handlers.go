package controllers

import (
	"context"
	"io"
	"net/http"
	"log"
)

type Storage interface {
	Upload(
		ctx context.Context,
		filename string,
		reader io.Reader,
		size int64,
	) error

	Download(
		ctx context.Context,
		filename string,
	) (io.ReadCloser, error)

}

type handler struct {
	storage Storage

}

func NewHandler(storage Storage) *handler{
	return &handler{
		storage: storage,
	}
}

func (h *handler) Upload(w http.ResponseWriter, r *http.Request) {
	err := h.storage.Upload(r.Context(), r.PathValue("filename"), r.Body, r.ContentLength)
	
	if err != nil{
		http.Error(w, err.Error(), http.StatusInternalServerError)
	}

	w.WriteHeader(http.StatusCreated)
}

func (h *handler) Download(w http.ResponseWriter, r *http.Request){

	object, err := h.storage.Download(r.Context(), r.PathValue("filename"))

	if err != nil{
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	defer object.Close()

	w.Header().Set("Content-Type", "application/octet-stream")
	_,err = io.Copy(w, object)
	
	if err != nil{
		log.Fatal("fail in download")
	}
	
}


func (h *handler) RegisterRoutes(mux *http.ServeMux){
	mux.HandleFunc("POST /files/{filename}", h.Upload)
    mux.HandleFunc("GET /files/{filename}", h.Download)
}