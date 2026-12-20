package storage

import (
    "github.com/minio/minio-go/v7"
	"context"
	"io"
)


type implStorage struct{
	client *minio.Client
	bucket 	      string
}

func NewMinioStorage(endpoint string, opts *minio.Options) (*implStorage, error) {
	client, err := minio.New(endpoint, opts)
	
	if err!=nil{
		return nil, err
	}

	implStorage := &implStorage{
		client: client,
		bucket: "documents",
	}


	ctx := context.Background()

	exist, err := implStorage.client.BucketExists(ctx, implStorage.bucket)

	if err!=nil {
		return nil, err;
	}

	if !exist {
		err := implStorage.client.MakeBucket(ctx, implStorage.bucket, minio.MakeBucketOptions{})
		if err != nil{
			return nil, err
		}
	}
	

	return implStorage, nil
}


func (implStorage *implStorage) Upload(ctx context.Context, filename string, reader io.Reader, size int64,) error {
	_,err := implStorage.client.PutObject(ctx, implStorage.bucket, filename, reader, size, minio.PutObjectOptions{});
	return err
}

func (implStorage *implStorage) Download(ctx context.Context, filename string) (io.ReadCloser, error) {
	object, err := implStorage.client.GetObject(ctx, implStorage.bucket, filename, minio.GetObjectOptions{})
	
	if err != nil{
		return nil, err
	}

	_, err = object.Stat()

	if err!=nil{
		object.Close()
		return nil, err;
	}
	

	return  object, nil
}

