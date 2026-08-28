routerAdd("POST", "/api/chat", (c) => {
    c.response().header().set("X-Frame-Options", "DENY");
    c.response().header().set("Content-Security-Policy", "frame-ancestors 'none'");
    c.response().header().set("X-Content-Type-Options", "nosniff");

    const info = $apis.requestInfo(c);
    if (!info.authRecord) {
        return c.json(401, { message: "Lutfen sorularinizi iletmek icin giris yapin." });
    }
    
    const data = info.data;
    if (!data.question || typeof data.question !== "string" || data.question.trim().length === 0) {
        return c.json(400, { message: "Gecerli bir soru metni girin." });
    }
    
    if (data.question.length > 1000) {
        return c.json(400, { message: "Sorunuz 1000 karakterden uzun olamaz (Maksimum 1000 karakter)." });
    }
    
    const res = $http.send({
        url: "http://127.0.0.1:8001/vector_search",
        method: "POST",
        body: JSON.stringify(data),
        headers: { "content-type": "application/json" },
        timeout: 30
    });
    
    const resData = JSON.parse(res.raw);
    
    if (res.statusCode === 200 && info.authRecord) {
        try {
            const collection = $app.dao().findCollectionByNameOrId("messages");
            const record = new Record(collection, {
                user: info.authRecord.id,
                question: data.question,
                answer: resData.answer || ""
            });
            $app.dao().saveRecord(record);
            
            const userMsgs = $app.dao().findRecordsByFilter(
                "messages",
                "user = '" + info.authRecord.id + "'",
                "-created",
                100,
                0
            );
            
            if (userMsgs.length > 20) {
                for (let i = 20; i < userMsgs.length; i++) {
                    $app.dao().deleteRecord(userMsgs[i]);
                }
            }
        } catch (err) {
            // Log error silently if message save fails
        }
    }
    
    return c.json(res.statusCode, resData);
});

routerAdd("DELETE", "/api/delete_vectors/:id", (c) => {
    c.response().header().set("X-Frame-Options", "DENY");
    c.response().header().set("Content-Security-Policy", "frame-ancestors 'none'");

    const info = $apis.requestInfo(c);
    if (!info.authRecord) {
        return c.json(401, { message: "Yetkisiz islem." });
    }
    const id = c.pathParam("id");
    const res = $http.send({
        url: "http://127.0.0.1:8001/delete_vectors/" + id,
        method: "DELETE",
        timeout: 10
    });
    return c.json(res.statusCode, JSON.parse(res.raw));
});

onRecordAfterDeleteRequest((e) => {
    try {
        $http.send({
            url: "http://127.0.0.1:8001/delete_vectors/" + e.record.id,
            method: "DELETE",
            timeout: 10
        });
    } catch (err) {
        // ignore
    }
}, "documents");
