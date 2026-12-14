const expertForm = document.querySelector("[data-expert-draft]");
if (expertForm) {
  expertForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const message = expertForm.querySelector("textarea").value;
    const draft = new Blob(["Candidature expert · Meka Lab\n\n", message], { type: "text/plain;charset=utf-8" });
    const url = URL.createObjectURL(draft);
    const link = document.createElement("a");
    link.href = url;
    link.download = "candidature-meka-lab.txt";
    link.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  });
}
