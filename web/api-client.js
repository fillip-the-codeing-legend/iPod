window.IPodAPI = {
  async request(url, options) {
    let response;
    try {
      response = await fetch(url, options);
    } catch {
      throw Object.assign(new Error("Fikk ikke kontakt med serveren."), { code: 503 });
    }

    let text;
    try {
      text = await response.text();
    } catch {
      throw Object.assign(new Error("Fikk ikke lest svaret fra serveren."), { code: 502 });
    }
    if (!text.trim()) {
      throw Object.assign(new Error("Serveren sendte et tomt svar."), { code: response.status >= 400 ? response.status : 502 });
    }
    let data;
    try {
      data = JSON.parse(text);
    } catch {
      const isHTML = /<\/?html|<!doctype/i.test(text);
      const code = response.status >= 400 ? response.status : 502;
      const message = isHTML ? "API-et sendte en nettside i stedet for JSON." : "API-et sendte ugyldig JSON.";
      throw Object.assign(new Error(message), { code });
    }

    if (!response.ok) {
      throw Object.assign(new Error(data.error || "Forespørselen mislyktes."), { code: response.status });
    }
    return data;
  },
  error(code, message) {
    return Object.assign(new Error(message || "Kontroller oppsettet og prøv igjen."), { code });
  },
  format(error) {
    return `${error.code || 500}: ${error.message || "Noe gikk galt."}`;
  }
};
