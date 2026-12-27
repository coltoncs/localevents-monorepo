package storage

import (
	"context"
	"fmt"
	"net/http"
	"net/http/httptest"
	"slices"
	"testing"

	"github.com/aws/aws-sdk-go-v2/credentials"
	"github.com/aws/aws-sdk-go-v2/service/s3"
)

// fakeBucket serves two one-object pages, then records deletes.
func fakeBucket(t *testing.T, deleteStatus int) (*R2Client, *[]string) {
	t.Helper()
	var deleted []string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodDelete {
			deleted = append(deleted, r.URL.Path)
			w.WriteHeader(deleteStatus)
			return
		}
		if got := r.URL.Query().Get("prefix"); got != "users/u1/" {
			t.Errorf("listed prefix %q", got)
		}
		key, more := "users/u1/a.png", "<IsTruncated>true</IsTruncated><NextContinuationToken>p2</NextContinuationToken>"
		if r.URL.Query().Get("continuation-token") == "p2" {
			key, more = "users/u1/b.png", "<IsTruncated>false</IsTruncated>"
		}
		w.Header().Set("Content-Type", "application/xml")
		fmt.Fprintf(w, `<ListBucketResult>%s<Contents><Key>%s</Key></Contents></ListBucketResult>`, more, key)
	}))
	t.Cleanup(srv.Close)
	return &R2Client{bucket: "b", client: s3.New(s3.Options{
		Region: "auto", BaseEndpoint: &srv.URL, UsePathStyle: true, RetryMaxAttempts: 1,
		Credentials: credentials.NewStaticCredentialsProvider("k", "s", ""),
	})}, &deleted
}

func TestDeletePrefix_AllPages(t *testing.T) {
	r2, deleted := fakeBucket(t, http.StatusNoContent)
	if err := r2.DeletePrefix(context.Background(), "users/u1/"); err != nil {
		t.Fatal(err)
	}
	if want := []string{"/b/users/u1/a.png", "/b/users/u1/b.png"}; !slices.Equal(*deleted, want) {
		t.Fatalf("deleted %v, want %v", *deleted, want)
	}
}

func TestDeletePrefix_ReportsFailure(t *testing.T) {
	r2, _ := fakeBucket(t, http.StatusForbidden)
	if err := r2.DeletePrefix(context.Background(), "users/u1/"); err == nil {
		t.Fatal("expected an error when an object can't be deleted")
	}
}
