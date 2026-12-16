FROM golang:1.26
WORKDIR /app
COPY main.go .
COPY go.mod .
COPY go.sum .
EXPOSE 7272
RUN go build main.go
CMD go run main.go
