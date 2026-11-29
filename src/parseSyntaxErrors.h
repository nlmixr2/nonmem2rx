#define getLine nonmem2rx_err_getLine
#define trans_syntax_error_report_fn0 nonmem2rx_trans_syntax_error_report_fn0
#define printSyntaxErrorHeader nonmem2rx_printSyntaxErrorHeader
#define printPriorLines nonmem2rx_printPriorLines
#define printErrorInfo nonmem2rx_printErrorInfo
#define printErrorLineHighlightPoint nonmem2rx_printErrorLineHighlightPoint
#define trans_syntax_error_report_fn nonmem2rx_trans_syntax_error_report_fn
#define printLineNumberAlone nonmem2rx_printLineNumberAlone
#define printErrorLineHighlight1 nonmem2rx_printErrorLineHighlight1
#define printErrorLineHighlight2 nonmem2rx_printErrorLineHighlight2
#define printErrorLineHiglightRegion nonmem2rx_printErrorLineHiglightRegion
#define updateSyntaxCol nonmem2rx_updateSyntaxCol
#define passErrorLine nonmem2rx_passErrorLine
#define record nonmem2rx_record

#define rx_suppress_syntax_info nonmem2rx_suppress_syntax_info
#define lastSyntaxErrorLine nonmem2rx_lastSyntaxErrorLine
#define isEsc nonmem2rx_isEsc
#define syntaxErrorExtra nonmem2rx_syntaxErrorExtra

/* The returned buffer comes from R_alloc(), so R reclaims it when the
   enclosing .Call() returns, also when an Rf_error() longjmp (e.g. an sbuf
   overflow while highlighting a huge line) skips the caller's cleanup. */
static inline char *getLine (char *src, int line, int *lloc) {
  int cur = 1, col=0, i;
  for(i = 0; src[i] != '\0' && cur != line; i++){
    if(src[i] == '\n') cur++;
  }
  for(col = 0; src[i + col] != '\n' && src[i + col] != '\0'; col++);
  *lloc=i+col;
  char *buf = R_alloc(col + 1, sizeof(char));
  memcpy(buf, src + i, col);
  buf[col] = '\0';
  return buf;
}

extern sbuf sbErr1;
extern sbuf sbErr2;
extern char *eBuf;
extern int eBufLast;
extern int syntaxErrorExtra;
extern int isEsc;
extern int rx_suppress_syntax_info;
extern int lastSyntaxErrorLine;
extern sbuf firstErr;
extern D_Parser *errP;
extern int lastSyntaxErrorLine;
extern int lastStrLoc;
extern const char *lastStr;
extern char * rc_dup_str(const char *s, const char *e);

extern const char *record;

static inline void trans_syntax_error_report_fn0(char *err){
  if (!rx_suppress_syntax_info){
    if (lastSyntaxErrorLine == 0){
      if (isEsc) {
        Rprintf(_("\033[1m%s record syntax error:\n================================================================================\033[0m"),
                   record);
      }
      else {
        Rprintf(_("%s record syntax error:\n================================================================================"), record);
      }
      lastSyntaxErrorLine=1;
    }
    if (isEsc) {
      Rprintf("\n\033[1m:ERR:\033[0m %s:\n",  err);
    }
    else {
      Rprintf("\n:ERR: %s:\n", err);
    }
  }
  if (firstErr.s[0] == 0) {
    sAppend(&firstErr, "%s", err);
  }
}

static inline void printSyntaxErrorHeader(void) {
  if (lastSyntaxErrorLine == 0){
    if (isEsc) {
      Rprintf(_("\033[1m%s record syntax error:\n================================================================================\033[0m"), record);
    }
    else {
      Rprintf(_("%s record syntax error:\n================================================================================"), record);
    }
    lastSyntaxErrorLine=1;
  }
}

static inline void printPriorLines(Parser *p) {
  char *buf;
  for (; lastSyntaxErrorLine < p->user.loc.line; lastSyntaxErrorLine++){
    /* release each line as it is printed rather than when the .Call()
       returns */
    const void *vmax = vmaxget();
    buf = getLine(eBuf, lastSyntaxErrorLine, &eBufLast);
    Rprintf("\n:%03d: %s", lastSyntaxErrorLine, buf);
    vmaxset(vmax);
  }
  if (lastSyntaxErrorLine < p->user.loc.line){
    Rprintf("\n");
    lastSyntaxErrorLine++;
  }
}

/* The report has shown the error's line, so the lines it prints next, before
   a later error or after the last one, start below it */
static inline void passErrorLine(Parser *p) {
  if (lastSyntaxErrorLine <= p->user.loc.line) {
    lastSyntaxErrorLine = p->user.loc.line + 1;
  }
}

static inline void printErrorInfo(Parser *p, char *err, int printLine) {
  if (printLine) {
    if (isEsc) {
      Rprintf("\n\033[1m:%03d:\033[0m %s:\n", p->user.loc.line, err);
    }
    else {
      Rprintf("\n:%03d: %s:\n", p->user.loc.line, err);
    }
  } else {
    if (isEsc){
      Rprintf(_("\n\n\033[1m%s syntax error\033[0m:\n"), record);
    }
    else{
      Rprintf(_("\n\n%s syntax error:\n"), record);
    }
    if (firstErr.s[0] == 0) {
      sAppend(&firstErr, "%s syntax error:\n", record);
    }
  }
}

static inline void printErrorLineHighlightPoint(Parser *p) {
  /* dparser may report many errors in one parse; release this line when
     done */
  const void *vmax = vmaxget();
  char *buf = getLine(eBuf, p->user.loc.line, &eBufLast);
  sAppend(&sbErr1, "      ");
  int i, len = strlen(buf);
  for (i = 0; i < p->user.loc.col && i < len - 1; i++){
    sAppend(&sbErr1, "%c", buf[i]);
  }
  /* never emit the line's terminating NUL: it would cut sbErr1 short */
  if (i < len) {
    if (isEsc) {
      sAppend(&sbErr1, "\033[35m\033[1m%c\033[0m", buf[i++]);
    }
    else {
      sAppend(&sbErr1, "%c", buf[i++]);
    }
  }
  for (; i < len; i++){
    sAppend(&sbErr1, "%c", buf[i]);
  }
  sAppend(&sbErr1, "\n      ");
  vmaxset(vmax);
  for (int i = 0; i < p->user.loc.col && i < len - 1; i++){
    sAppendN(&sbErr1, " ", 1);
  }
  if (isEsc) {
    sAppend(&sbErr1, "\033[35m\033[1m^\033[0m");
  }
  else {
    sAppend(&sbErr1, "^");
  }
  if (syntaxErrorExtra > 0 && syntaxErrorExtra < 40){
    for (int i = syntaxErrorExtra; i--;) {
      sAppend(&sbErr1, "~");
    }
  }
  syntaxErrorExtra=0;
}

static inline void trans_syntax_error_report_fn(char *err) {
  if (!rx_suppress_syntax_info){
    printSyntaxErrorHeader();
    Parser *p = (Parser *)errP;
    printPriorLines(p);
    sClear(&sbErr1);
    sClear(&sbErr2);
    printErrorLineHighlightPoint(p);
    passErrorLine(p);
    printErrorInfo(p, err, 1);
    Rprintf("%s", sbErr1.s);
  }
  if (firstErr.s[0] == 0) {
    sAppend(&firstErr, "%s", err);
  }
}

static inline void printLineNumberAlone(Parser *p) {
  if (isEsc) {
    sAppend(&sbErr1, "\033[1m:%03d:\033[0m ", p->user.loc.line);
  }
  else {
    sAppend(&sbErr1, ":%03d: ", p->user.loc.line);
  }
  if (firstErr.s[0] == 0) {
    sAppend(&sbErr2, ":%03d: ", p->user.loc.line);
  }
}

static inline void printErrorLineHighlight1(Parser *p, char *buf, int len) {
  int i;
  for (i = 0; i < p->user.loc.col && i < len - 1; i++){
    sAppend(&sbErr1, "%c", buf[i]);
    if (firstErr.s[0] == 0) {
      sAppend(&sbErr2, "%c", buf[i]);
    }
  }
  /* never emit the line's terminating NUL: it would cut sbErr1/sbErr2 short */
  if (i < len) {
    if (isEsc) {
      sAppend(&sbErr1, "\033[35m\033[1m%c\033[0m", buf[i++]);
    }
    else {
      sAppend(&sbErr1, "%c", buf[i++]);
    }
    if (firstErr.s[0] == 0) {
      sAppend(&sbErr2, "%c", buf[i-1]);
    }
  }
  for (; i < len; i++){
    sAppend(&sbErr1, "%c", buf[i]);
    if (firstErr.s[0] == 0) {
      sAppend(&sbErr2, "%c", buf[i]);
    }
  }
}

static inline void printErrorLineHighlight2(Parser *p, int len) {
  sAppend(&sbErr1, "\n      ");
  if (firstErr.s[0] == 0) {
    sAppendN(&sbErr2, "\n      ", 7);
  }
  for (int i = 0; i < p->user.loc.col && i < len - 1; i++){
    sAppendN(&sbErr1, " ", 1);
    if (firstErr.s[0] == 0) {
      sAppendN(&sbErr2, " ", 1);
    }
  }
  if (isEsc) {
    sAppendN(&sbErr1, "\033[35m\033[1m^\033[0m", 14);
  }
  else {
    sAppendN(&sbErr1, "^", 1);
  }
  if (firstErr.s[0] == 0) {
    sAppendN(&sbErr2, "^", 1);
  }
}

static inline void printErrorLineHiglightRegion(Parser *p) {
  /* dparser may report many errors in one parse; release this line when
     done */
  const void *vmax = vmaxget();
  char *buf = getLine(eBuf, p->user.loc.line, &eBufLast);
  printLineNumberAlone(p);
  int len= strlen(buf);
  printErrorLineHighlight1(p, buf, len);
  printErrorLineHighlight2(p, len);
  vmaxset(vmax);
  passErrorLine(p);
}


static inline void nonmem2rxSyntaxError(struct D_Parser *ap) {
  if (!rx_suppress_syntax_info){
    /* printErrorInfo() fills firstErr with the header, so decide up front
       whether this is the first error and should carry the highlight too */
    int isFirstErr = firstErr.s[0] == 0;
    printSyntaxErrorHeader();
    Parser *p = (Parser *)ap;
    printPriorLines(p);
    /* read only p->user here: dparser's internal nodes (PNode, SNode) change
       layout with the flags dparser is built with (TRACK_PNODES) */
    sClear(&sbErr1);
    sClear(&sbErr2);
    printErrorLineHiglightRegion(p);
    printErrorInfo(p, 0, 0);
    Rprintf("%s", sbErr1.s);
    if (isFirstErr) {
      sAppend(&firstErr, "\n%s", sbErr2.s);
      sAppendN(&firstErr, "\nmore errors could be listed above", 34);
    }
  }
}

static inline void updateSyntaxCol(void) {
  int i = lastStrLoc, lineNum=1, colNum=0;
  for(i = 0; eBuf[i] != '\0' && lastStr != eBuf + i; i++){
    if(eBuf[i] == '\n'){
      lineNum++;
      colNum=0;
    } else {
      colNum++;
    }
  }
  lastStrLoc=i;
  Parser *p = (Parser *)errP;
  p->user.loc.line=lineNum;
  p->user.loc.col=colNum;
}

static inline void finalizeSyntaxError(void) {
  if (firstErr.s[0] != 0) {
    if(!rx_suppress_syntax_info){
      /* the source lines from lastSyntaxErrorLine on, which the report has
         not shown yet */
      int line = 1;
      const char *s = eBuf;
      for (; *s != '\0' && line < lastSyntaxErrorLine; s++) {
        if (*s == '\n') line++;
      }
      if (*s != '\0') {
        Rprintf("\n:%03d: ", line);
        for (; *s != '\0'; s++) {
          if (*s == '\n') {
            Rprintf("\n:%03d: ", ++line);
          } else {
            Rprintf("%c", *s);
          }
        }
      }
      if (isEsc){
        Rprintf("\n\033[1m================================================================================\033[0m\n");
      }
      else {
        Rprintf("\n================================================================================\n");
      }
    }
    char *v= rc_dup_str(firstErr.s, 0);
    sClear(&firstErr);
    Rf_errorcall(R_NilValue, "%s", v);
  }
}
