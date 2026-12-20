FROM golang:1.25-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY main.go ./
RUN CGO_ENABLED=0 go build -o /reports .

FROM scratch
COPY --from=build /reports /reports
USER 65532:65532
EXPOSE 8080
ENTRYPOINT ["/reports"]
